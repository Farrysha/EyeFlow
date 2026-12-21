// Real data for the Reports page (FR-06), read from Supabase.
//
//  • Costing   → this month's verified production records × ingredients.current_unit_cost
//  • Wastage   → this month's verified production records (qty_wasted by batch, stage, reason)
//  • Inventory → ingredient list (stock comes with FR-04 ingredient batches)
//
// Tables/columns are created by
// supabase/migrations/20261221000000_production_and_reports.sql

import 'package:supabase_flutter/supabase_flutter.dart';

import '../pages/reports.dart';

class SupabaseReportsRepository implements ReportsRepository {
  SupabaseReportsRepository({SupabaseClient? client, this.verifiedOnly = true})
    : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  /// FR-06: reports use verified production records only. Set to false to
  /// also count "Pending" records (handy for testing before FR-03 exists).
  /// Rejected records are always left out.
  final bool verifiedOnly;

  static const _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  // ── shared loading ─────────────────────────────────────────────────────────
  Future<List<_Log>> _thisMonthLogs() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month);
    var query = _db
        .from('production_logs')
        .select(
          'batch_no, stage_name, qty_produced, qty_wasted, wastage_reason, status, logged_at, '
          'products(product_name), '
          'production_ingredients(qty_used, ingredients(name, unit_of_measure, current_unit_cost))',
        )
        .gte('logged_at', from.toUtc().toIso8601String())
        .neq('status', 'Rejected');
    if (verifiedOnly) query = query.eq('status', 'Verified');
    final rows = await query.order('logged_at', ascending: false);
    return (rows as List).map((r) => _Log.fromMap(r)).toList();
  }

  String _periodLabel() => _months[DateTime.now().month - 1];

  // ── Costing ────────────────────────────────────────────────────────────────
  @override
  Future<CostingReport> fetchCosting() async {
    final logs = await _thisMonthLogs();
    final byIngredient = <String, double>{};
    final units = <String, int>{};
    final cost = <String, double>{};
    for (final l in logs) {
      units.update(l.product, (v) => v + l.output, ifAbsent: () => l.output);
      for (final i in l.ingredients) {
        byIngredient.update(i.name, (v) => v + i.cost, ifAbsent: () => i.cost);
        cost.update(l.product, (v) => v + i.cost, ifAbsent: () => i.cost);
      }
      cost.putIfAbsent(l.product, () => 0);
    }
    return CostingReport(
      periodLabel: _periodLabel(),
      ingredients: [
        for (final e in byIngredient.entries) IngredientCost(e.key, e.value),
      ],
      products: [
        for (final p in units.keys)
          ProductCost(name: p, units: units[p]!, totalCost: cost[p] ?? 0),
      ]..sort((a, b) => b.totalCost.compareTo(a.totalCost)),
    );
  }

  // ── Wastage ────────────────────────────────────────────────────────────────
  @override
  Future<WastageReport> fetchWastage() async {
    final logs = await _thisMonthLogs();
    var produced = 0, wasted = 0;
    var wasteCost = 0.0;
    final reasons = <String, int>{};
    final stages = <String, int>{};
    final wastedIng = <String, _WasteAcc>{};
    final batches = <BatchWastage>[];

    for (final l in logs) {
      produced += l.output + l.wasted;
      wasted += l.wasted;
      if (l.wasted == 0) continue;
      final share = l.wasteShare;
      batches.add(BatchWastage(l.batchNo, l.product, _round1(share * 100)));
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
  /// Stock levels come from ingredient batches (INGREDIENT_BATCH.qty_remaining),
  /// which are created by FR-04 Inventory. That table does not exist yet, so
  /// only the ingredient count is shown for now.
  @override
  Future<InventoryReport> fetchInventory() async {
    final rows = await _db
        .from('ingredients')
        .select('name, unit_of_measure')
        .order('name');
    // Items stay empty (shows "No inventory data yet.") rather than showing
    // every ingredient as 0 in stock.
    return InventoryReport(
      totalItems: (rows as List).length,
      lowStockCount: 0,
      items: const [],
    );
  }
}

// ── helpers ──────────────────────────────────────────────────────────────────
double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
double _round1(double v) => (v * 10).roundToDouble() / 10;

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
    required this.stage,
    required this.product,
    required this.output,
    required this.wasted,
    required this.reason,
    required this.ingredients,
  });

  final String batchNo, product, stage;
  final int output, wasted;
  final String? reason;
  final List<_UsedIngredient> ingredients;

  /// Fraction of what went into this batch that ended up as waste.
  double get wasteShare =>
      output + wasted == 0 ? 0 : wasted / (output + wasted);

  factory _Log.fromMap(Map<String, dynamic> m) {
    final product = m['products'] as Map<String, dynamic>?;
    return _Log(
      batchNo: m['batch_no'] ?? '',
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
            _d(pi['ingredients']?['current_unit_cost']),
          ),
      ],
    );
  }
}
