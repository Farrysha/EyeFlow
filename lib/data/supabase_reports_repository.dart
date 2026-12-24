// Real data for the Reports page (FR-06), read from Supabase.
//
//  • Costing   → verified production records in the chosen period/product ×
//                unit cost of the batch consumed (ingredient_batch.unit_cost,
//                or ingredients.current_unit_cost if no batch was recorded);
//                margin against products.selling_price
//  • Wastage   → the same records (qty_wasted by batch, stage, reason)
//  • Inventory → ingredient_batch.qty_remaining per ingredient vs ingredients.par_level
//
// Tables/columns are created by
// supabase/migrations/20261221000000_production_and_reports.sql

import 'package:supabase_flutter/supabase_flutter.dart';

import '../pages/reports.dart';
import 'production_repository.dart' show productionStages;

class SupabaseReportsRepository implements ReportsRepository {
  SupabaseReportsRepository({SupabaseClient? client, this.verifiedOnly = true})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  /// FR-06: reports use verified production records only. Set to false to
  /// also count "Pending" records (handy for testing before FR-03 exists).
  /// Rejected records are always left out.
  final bool verifiedOnly;

  // ── shared loading ─────────────────────────────────────────────────────────
  /// Production records in the filter's date range (and product, if chosen).
  Future<List<dynamic>> _rows(ReportFilter f) async {
    var query = _db
        .from('production_logs')
        .select(
      'product_id, batch_no, stage_name, qty_produced, qty_wasted, '
          'wastage_reason, status, logged_at, '
          'products(product_name, selling_price), '
          'production_ingredients(qty_used, '
          'ingredients(name, unit_of_measure, current_unit_cost), '
          'ingredient_batch(unit_cost))',
    )
        .gte('logged_at', f.from.toUtc().toIso8601String())
        .lt(
      'logged_at',
      DateTime(
        f.to.year,
        f.to.month,
        f.to.day + 1,
      ).toUtc().toIso8601String(),
    )
        .neq('status', 'Rejected');
    if (verifiedOnly) query = query.eq('status', 'Verified');
    if (f.productId != null) query = query.eq('product_id', f.productId!);
    return await query.order('logged_at', ascending: false) as List;
  }

  @override
  Future<List<ReportProduct>> fetchProducts() async {
    final rows = await _db
        .from('products')
        .select('product_id, product_name')
        .order('product_name');
    return [
      for (final r in rows as List)
        ReportProduct(r['product_id'].toString(), r['product_name'] ?? ''),
    ];
  }

  @override
  Future<CostingReport> fetchCosting([ReportFilter? filter]) async {
    final f = filter ?? ReportFilter.thisMonth();
    // FR-06 exception: a product without a BOM recipe cannot be costed.
    if (f.productId != null) {
      final bom = await _db
          .from('bom_recipe')
          .select('product_id')
          .eq('product_id', f.productId!)
          .limit(1);
      if ((bom as List).isEmpty) {
        return CostingReport(
          periodLabel: f.label,
          ingredients: const [],
          products: const [],
          noRecipe: true,
        );
      }
    }
    final report = buildCosting(
      await _rows(f),
      now: DateTime.now(),
      verifiedOnly: verifiedOnly,
      periodLabel: f.label,
    );
    await _storeUnitCosts(report);
    return report;
  }

  /// BR-05 / FR-06 post-condition: keep products.calculated_unit_cost up to
  /// date for reuse. Best effort – the report still shows if this is refused.
  Future<void> _storeUnitCosts(CostingReport report) async {
    for (final p in report.products) {
      if (p.productId == null || p.units == 0) continue;
      try {
        await _db
            .from('products')
            .update({
          'calculated_unit_cost': double.parse(
            p.costPerUnit.toStringAsFixed(4),
          ),
        })
            .eq('product_id', p.productId!);
      } catch (_) {
        /* no permission or offline – not needed to show the report */
      }
    }
  }

  @override
  Future<WastageReport> fetchWastage([ReportFilter? filter]) async =>
      buildWastage(
        await _rows(filter ?? ReportFilter.thisMonth()),
        verifiedOnly: verifiedOnly,
      );

  @override
  Future<InventoryReport> fetchInventory() async => buildInventory(
    await _db
        .from('ingredient_batch')
        .select(
      'ingredient_id, qty_remaining, '
          'ingredients(name, unit_of_measure, par_level)',
    ),
  );

  // ── Calculations (pure, no network – unit tested in test/reports_test.dart)
  /// Rows as returned by the production_logs query. Rejected records are
  /// always dropped; with [verifiedOnly], so are Pending ones (FR-06).
  static List<_Log> _logs(List<dynamic> rows, bool verifiedOnly) => [
    for (final r in rows)
      if (r['status'] != 'Rejected' &&
          (!verifiedOnly || r['status'] == 'Verified'))
        _Log.fromMap(Map<String, dynamic>.from(r as Map)),
  ];

  // ── Costing ────────────────────────────────────────────────────────────────
  /// Cost of each record = Σ qty_used × current_unit_cost of its ingredients.
  /// A product's cost adds up every stage; its units come from [_batches].
  static CostingReport buildCosting(
      List<dynamic> rows, {
        required DateTime now,
        bool verifiedOnly = true,
        String? periodLabel,
      }) {
    final logs = _logs(rows, verifiedOnly);
    final byIngredient = <String, double>{};
    final units = <String, int>{};
    final cost = <String, double>{};
    final info = <String, _Log>{}; // product name -> a record (id, price)
    for (final l in logs) {
      info.putIfAbsent(l.product, () => l);
      for (final i in l.ingredients) {
        byIngredient.update(i.name, (v) => v + i.cost, ifAbsent: () => i.cost);
        cost.update(l.product, (v) => v + i.cost, ifAbsent: () => i.cost);
      }
      cost.putIfAbsent(l.product, () => 0);
    }
    for (final b in _batches(logs)) {
      units.update(b.product, (v) => v + b.output, ifAbsent: () => b.output);
    }
    return CostingReport(
      periodLabel: periodLabel ?? ReportFilter.thisMonth(now).label,
      ingredients: [
        for (final e in byIngredient.entries) IngredientCost(e.key, e.value),
      ],
      products: [
        for (final p in units.keys)
          ProductCost(
            name: p,
            units: units[p]!,
            totalCost: cost[p] ?? 0,
            sellingPrice: info[p]?.sellingPrice,
            productId: info[p]?.productId,
          ),
      ]..sort((a, b) => b.totalCost.compareTo(a.totalCost)),
    );
  }

  /// One entry per batch. A batch has one record per stage, so its output is
  /// taken from its latest stage only; units wasted are added up.
  static Iterable<_Batch> _batches(List<_Log> logs) {
    final batches = <(String, String), _Batch>{};
    for (final l in logs) {
      final batch = batches.putIfAbsent((
      l.product,
      l.batchNo,
      ), () => _Batch(l.product, l.batchNo));
      final stage = productionStages.indexOf(l.stage);
      if (batch.stage == null || stage > batch.stage!) {
        batch
          ..stage = stage
          ..output = l.output;
      } else if (stage == batch.stage) {
        batch.output += l.output;
      }
      batch.wasted += l.wasted;
    }
    return batches.values;
  }

  // ── Wastage ────────────────────────────────────────────────────────────────
  /// Wastage rate = units wasted at any stage ÷ (units produced + wasted),
  /// with each batch's units counted once. A record's waste cost is its
  /// ingredient cost × the share wasted at that stage.
  static WastageReport buildWastage(
      List<dynamic> rows, {
        bool verifiedOnly = true,
      }) {
    final logs = _logs(rows, verifiedOnly);
    var produced = 0, wasted = 0;
    var wasteCost = 0.0;
    final reasons = <String, int>{};
    final stages = <String, int>{};
    final wastedIng = <String, _WasteAcc>{};
    final batches = <BatchWastage>[];

    for (final b in _batches(logs)) {
      final total = b.output + b.wasted;
      produced += total;
      wasted += b.wasted;
      if (b.wasted == 0) continue;
      batches.add(
        BatchWastage(b.batchNo, b.product, _round1(b.wasted * 100 / total)),
      );
    }

    for (final l in logs) {
      if (l.wasted == 0) continue;
      final share = l.wasteShare;
      stages.update(l.stage, (v) => v + l.wasted, ifAbsent: () => l.wasted);
      reasons.update(
        l.reason ?? 'Unspecified',
            (v) => v + l.wasted,
        ifAbsent: () => l.wasted,
      );
      for (final i in l.ingredients) {
        wasteCost += i.cost * share;
        wastedIng.putIfAbsent(i.name, () => _WasteAcc(i.unit))
          ..qty += i.qty * share
          ..cost += i.cost * share;
      }
    }

    final topIngredients = [
      for (final e in wastedIng.entries)
        WastedIngredient(
          e.key,
          _round1(e.value.qty),
          e.value.unit,
          e.value.cost,
        ),
    ]..sort((a, b) => b.cost.compareTo(a.cost));

    batches.sort((a, b) => b.percent.compareTo(a.percent));
    final reasonList = [
      for (final e in reasons.entries)
        WastageReason(e.key, _round1(e.value * 100 / wasted)),
    ]..sort((a, b) => b.percent.compareTo(a.percent));

    return WastageReport(
      ratePercent: produced == 0 ? 0 : _round1(wasted * 100 / produced),
      wasteCost: wasteCost,
      batches: batches.take(10).toList(),
      reasons: reasonList,
      topIngredients: topIngredients.take(5).toList(),
      stages: [for (final e in stages.entries) StageWastage(e.key, e.value)]
        ..sort((a, b) => b.qty.compareTo(a.qty)),
    );
  }

  // ── Inventory ──────────────────────────────────────────────────────────────
  /// Current stock per ingredient = sum of qty_remaining over its lots in
  /// ingredient_batch (FR-04). Minimum = ingredients.par_level.
  /// Same numbers as the Inventory page: only ingredients that have at least
  /// one lot are listed, and "low" means below 90% of par level.
  static InventoryReport buildInventory(List<dynamic> rows) {
    final byIngredient = <String, InventoryItem>{};
    for (final r in rows) {
      final ing = r['ingredients'] as Map<String, dynamic>?;
      final id = r['ingredient_id'].toString();
      final prev = byIngredient[id];
      byIngredient[id] = InventoryItem(
        ing?['name'] ?? 'Unknown',
        (prev?.stock ?? 0) + _d(r['qty_remaining']),
        _d(ing?['par_level']),
        ing?['unit_of_measure'] ?? '',
      );
    }
    final items = byIngredient.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return InventoryReport(
      totalItems: items.length,
      lowStockCount: items.where((i) => i.status != StockStatus.ok).length,
      items: items,
    );
  }
}

// ── helpers ──────────────────────────────────────────────────────────────────
double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
double _round1(double v) => (v * 10).roundToDouble() / 10;

class _Batch {
  _Batch(this.product, this.batchNo);
  final String product, batchNo;
  int? stage;
  int output = 0, wasted = 0;
}

class _WasteAcc {
  _WasteAcc(this.unit);
  final String unit;
  double qty = 0, cost = 0;
}

class _UsedIngredient {
  _UsedIngredient(this.name, this.unit, this.qty, this.unitCost);
  final String name, unit;
  final double qty, unitCost;
  double get cost => qty * unitCost;
}

class _Log {
  _Log({
    required this.batchNo,
    this.productId,
    this.sellingPrice,
    required this.stage,
    required this.product,
    required this.output,
    required this.wasted,
    required this.reason,
    required this.ingredients,
  });

  final String batchNo, product, stage;
  final String? productId;
  final double? sellingPrice;
  final int output, wasted;
  final String? reason;
  final List<_UsedIngredient> ingredients;

  /// Fraction of what went into this stage that ended up as waste.
  double get wasteShare =>
      output + wasted == 0 ? 0 : wasted / (output + wasted);

  factory _Log.fromMap(Map<String, dynamic> m) {
    final product = m['products'] as Map<String, dynamic>?;
    return _Log(
      batchNo: m['batch_no'] ?? '',
      productId: m['product_id']?.toString(),
      sellingPrice: (product?['selling_price'] as num?)?.toDouble(),
      stage: m['stage_name'] ?? '',
      product: product?['product_name'] ?? 'Unknown product',
      output: (m['qty_produced'] as num?)?.toInt() ?? 0,
      wasted: (m['qty_wasted'] as num?)?.toInt() ?? 0,
      reason: m['wastage_reason'],
      ingredients: [
        for (final pi in (m['production_ingredients'] as List? ?? []))
          _UsedIngredient(
            pi['ingredients']?['name'] ?? 'Unknown',
            pi['ingredients']?['unit_of_measure'] ?? '',
            _d(pi['qty_used']),
            // Cost of the batch actually consumed (FR-06); falls back to the
            // ingredient's current cost when no batch was recorded.
            (pi['ingredient_batch']?['unit_cost'] as num?)?.toDouble() ??
                _d(pi['ingredients']?['current_unit_cost']),
          ),
      ],
    );
  }
}
