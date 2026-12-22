// EyeFlow – UI-08 Reports (Costing & Analytics, FR-06)
//
// One page with three tabs: Costing, Wastage, Inventory.
//
// The page does NOT hold any hardcoded numbers itself. It asks a
// ReportsRepository for data:
//
//   ReportsPage ──asks──▶ ReportsRepository ──▶ SupabaseReportsRepository (default)
//                                           ├─▶ MockReportsRepository (sample numbers)
//                                           └─▶ EmptyReportsRepository (no data)
//
// To preview the layout with sample numbers, use:
//   ReportsPage(repository: const MockReportsRepository())
//
// Open it from the Home Dashboard with:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsPage()));

import 'ai_assistant.dart';

import 'package:flutter/material.dart';

import '../data/supabase_reports_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Colours (private to this file)
// ─────────────────────────────────────────────────────────────────────────────
class _C {
  static const red = Color(0xFFC0120C);
  static const black = Colors.black;
  static const track = Color(0xFFEBEBEB);
  static const zebra = Color(0xFFEDEDED);
  static const grey = Color(0xFF707070);
  static const lightGrey = Color(0xFFBDBDBD);
}

// ─────────────────────────────────────────────────────────────────────────────
// Models – what the page needs from the database
// Totals, averages and statuses are CALCULATED here, not stored, so they stay
// correct whatever data the repository returns.
// ─────────────────────────────────────────────────────────────────────────────

// Costing ---------------------------------------------------------------------
class IngredientCost {
  const IngredientCost(this.name, this.cost);
  final String name;
  final double cost; // RM
}

class ProductCost {
  const ProductCost({
    required this.name,
    required this.units,
    required this.totalCost,
    this.sellingPrice,
    this.productId,
  });
  final String name;
  final int units;
  final double totalCost; // RM
  final double? sellingPrice; // RM per unit, products.selling_price
  final String? productId;

  double get costPerUnit => units == 0 ? 0 : totalCost / units;

  /// FR-06: profit margin against the selling price, as a percentage.
  /// Null ("Not available") when no selling price is set.
  double? get marginPercent {
    final price = sellingPrice;
    if (price == null || price <= 0 || units == 0) return null;
    return (price - costPerUnit) / price * 100;
  }
}

class CostingReport {
  const CostingReport({
    required this.periodLabel,
    required this.ingredients,
    required this.products,
    this.noRecipe = false,
  });
  final String periodLabel; // e.g. "NOV"
  final List<IngredientCost> ingredients;
  final List<ProductCost> products;

  /// FR-06 exception: the selected product has no BOM recipe.
  final bool noRecipe;

  double get totalCost => products.fold(0.0, (sum, p) => sum + p.totalCost);
  int get totalUnits => products.fold(0, (sum, p) => sum + p.units);
  double get avgCostPerUnit => totalUnits == 0 ? 0 : totalCost / totalUnits;
}

// Wastage ---------------------------------------------------------------------
class BatchWastage {
  const BatchWastage(this.batchNo, this.product, this.percent);
  final String batchNo;
  final String product;
  final double percent;
}

class WastageReason {
  const WastageReason(this.name, this.percent);
  final String name;
  final double percent;
}

class StageWastage {
  const StageWastage(this.stage, this.qty);
  final String stage;
  final int qty; // units wasted
}

class WastedIngredient {
  const WastedIngredient(this.name, this.qty, this.unit, this.cost);
  final String name;
  final double qty;
  final String unit;
  final double cost; // RM
}

class WastageReport {
  const WastageReport({
    required this.ratePercent,
    required this.wasteCost,
    required this.batches,
    required this.reasons,
    required this.topIngredients,
    this.stages = const [],
  });
  final List<StageWastage> stages;
  final double ratePercent;
  final double wasteCost; // RM
  final List<BatchWastage> batches;
  final List<WastageReason> reasons;
  final List<WastedIngredient> topIngredients;
}

// Inventory -------------------------------------------------------------------
enum StockStatus { ok, low, critical }

class InventoryItem {
  const InventoryItem(this.name, this.stock, this.min, this.unit);
  final String name;
  final double stock;
  final double min;
  final String unit;

  /// Matches the Inventory page: OK at or above 90% of the minimum (par
  /// level) or when no minimum is set, LOW below that, CRITICAL under 75%.
  StockStatus get status {
    if (min <= 0 || stock >= min * 0.9) return StockStatus.ok;
    if (stock < min * 0.75) return StockStatus.critical;
    return StockStatus.low;
  }
}

class InventoryReport {
  const InventoryReport({
    required this.totalItems,
    required this.lowStockCount,
    required this.items,
  });
  final int totalItems;
  final int lowStockCount;
  final List<InventoryItem> items;
}

// ─────────────────────────────────────────────────────────────────────────────
// Repository – the ONLY place that knows where data comes from
// ─────────────────────────────────────────────────────────────────────────────
/// Product and date range chosen on the Reports page (FR-06 input).
class ReportFilter {
  const ReportFilter({required this.from, required this.to, this.productId});

  /// The current calendar month, all products – the default view.
  factory ReportFilter.thisMonth([DateTime? now]) {
    final n = now ?? DateTime.now();
    return ReportFilter(
      from: DateTime(n.year, n.month),
      to: DateTime(n.year, n.month + 1, 0),
    );
  }

  final DateTime from; // first day, inclusive
  final DateTime to; // last day, inclusive
  final String? productId; // null = all products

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

  /// "DEC" for a whole calendar month, otherwise "1/12–21/12".
  String get label {
    final wholeMonth =
        from.day == 1 &&
        to.year == from.year &&
        to.month == from.month &&
        to.day == DateTime(from.year, from.month + 1, 0).day;
    if (wholeMonth) return _months[from.month - 1];
    return '${from.day}/${from.month}–${to.day}/${to.month}';
  }

  ReportFilter copyWith({DateTime? from, DateTime? to, String? productId}) =>
      ReportFilter(
        from: from ?? this.from,
        to: to ?? this.to,
        productId: productId ?? this.productId,
      );

  ReportFilter allProducts() => ReportFilter(from: from, to: to);
}

/// A product the manager can filter by.
class ReportProduct {
  const ReportProduct(this.id, this.name);
  final String id, name;
}

abstract class ReportsRepository {
  Future<CostingReport> fetchCosting([ReportFilter? filter]);
  Future<WastageReport> fetchWastage([ReportFilter? filter]);
  Future<InventoryReport> fetchInventory();
  Future<List<ReportProduct>> fetchProducts();
}

/// Sample data for previewing the layout without a database.
/// The real data comes from SupabaseReportsRepository.
class MockReportsRepository implements ReportsRepository {
  const MockReportsRepository();

  static const _delay = Duration(milliseconds: 400); // simulates network

  @override
  Future<List<ReportProduct>> fetchProducts() async => const [];

  @override
  Future<CostingReport> fetchCosting([ReportFilter? filter]) async {
    await Future.delayed(_delay);
    return const CostingReport(
      periodLabel: 'NOV',
      ingredients: [
        IngredientCost('Wheat Flour', 6263),
        IngredientCost('Butter', 4789),
        IngredientCost('Sugar', 2579),
        IngredientCost('Eggs', 2210),
        IngredientCost('Cooking oil', 1658),
        IngredientCost('Others', 921),
      ],
      products: [
        ProductCost(name: 'Product A', units: 1200, totalCost: 5760),
        ProductCost(name: 'Product B', units: 2400, totalCost: 5040),
        ProductCost(name: 'Product C', units: 1800, totalCost: 5310),
        ProductCost(name: 'Product D', units: 3000, totalCost: 2310),
      ],
    );
  }

  @override
  Future<WastageReport> fetchWastage([ReportFilter? filter]) async {
    await Future.delayed(_delay);
    return const WastageReport(
      ratePercent: 6.8,
      wasteCost: 1252,
      batches: [
        BatchWastage('B-2041', 'Product A', 8.4),
        BatchWastage('B-2042', 'Product B', 3.1),
        BatchWastage('B-2043', 'Product C', 11.2),
        BatchWastage('B-2044', 'Product D', 2.5),
      ],
      reasons: [
        WastageReason('Overbaked', 38),
        WastageReason('Expired', 27),
        WastageReason('Spillage', 20),
        WastageReason('Rejected', 15),
      ],
      topIngredients: [
        WastedIngredient('Butter', 21, 'kg', 441),
        WastedIngredient('Wheat Flour', 38, 'kg', 171),
        WastedIngredient('Cocoa', 6, 'kg', 132),
      ],
    );
  }

  @override
  Future<InventoryReport> fetchInventory() async {
    await Future.delayed(_delay);
    return const InventoryReport(
      totalItems: 128,
      lowStockCount: 7,
      items: [
        InventoryItem('Wheat Flour', 45, 20, 'kg'),
        InventoryItem('Sugar', 12, 15, 'kg'),
        InventoryItem('Butter', 8, 10, 'kg'),
        InventoryItem('Eggs', 240, 120, 'pcs'),
        InventoryItem('Yeast', 2, 3, 'kg'),
        InventoryItem('Cooking Oil', 100, 80, 'L'),
        InventoryItem('Packaging', 600, 300, 'pcs'),
      ],
    );
  }
}

/// Returns no data at all (useful for tests).
class EmptyReportsRepository implements ReportsRepository {
  const EmptyReportsRepository();

  @override
  Future<List<ReportProduct>> fetchProducts() async => const [];

  @override
  Future<CostingReport> fetchCosting([ReportFilter? filter]) async =>
      const CostingReport(periodLabel: '-', ingredients: [], products: []);

  @override
  Future<WastageReport> fetchWastage([ReportFilter? filter]) async =>
      const WastageReport(
        ratePercent: 0,
        wasteCost: 0,
        batches: [],
        reasons: [],
        topIngredients: [],
      );

  @override
  Future<InventoryReport> fetchInventory() async =>
      const InventoryReport(totalItems: 0, lowStockCount: 0, items: []);
}

// ─────────────────────────────────────────────────────────────────────────────
// Formatting helpers
// ─────────────────────────────────────────────────────────────────────────────
String _group(String digits) =>
    digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// 18420 → "RM 18,420"   |   2.19 (decimals: 2) → "RM 2.19"
String _money(double v, {int decimals = 0}) {
  final parts = v.toStringAsFixed(decimals).split('.');
  final whole = _group(parts[0]);
  return decimals > 0 ? 'RM $whole.${parts[1]}' : 'RM $whole';
}

String _int(int v) => _group(v.toString());

/// 45.0 → "45"   |   6.8 → "6.8"
String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────
enum ReportTab { costing, wastage, inventory }

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, this.repository, this.onAskAi});

  /// Where the data comes from. Defaults to Supabase.
  final ReportsRepository? repository;

  /// Called when "ASK AI ASSISTANT" is tapped (e.g. open the chatbot page).
  final VoidCallback? onAskAi;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final ReportsRepository _repo =
      widget.repository ?? SupabaseReportsRepository();

  ReportTab _tab = ReportTab.costing;

  /// Product and date range for Costing and Wastage (FR-06 input).
  ReportFilter _filter = ReportFilter.thisMonth();
  List<ReportProduct> _products = [];

  // `late` = each report is only requested the first time its tab is opened.
  late Future<CostingReport> _costing = _repo.fetchCosting(_filter);
  late Future<WastageReport> _wastage = _repo.fetchWastage(_filter);
  late Future<InventoryReport> _inventory = _repo.fetchInventory();

  @override
  void initState() {
    super.initState();
    _repo
        .fetchProducts()
        .then((p) {
          if (mounted) setState(() => _products = p);
        })
        .catchError((_) {});
  }

  void _applyFilter(ReportFilter f) {
    setState(() {
      _filter = f;
      _costing = _repo.fetchCosting(f);
      _wastage = _repo.fetchWastage(f);
    });
  }

  Future<void> _pickDates() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _filter.from, end: _filter.to),
    );
    if (picked != null) {
      _applyFilter(_filter.copyWith(from: picked.start, to: picked.end));
    }
  }

  void _askAi() {
    if (widget.onAskAi != null) {
      widget.onAskAi!();
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const AiAssistantPage()));
    }
  }

  Widget _body() {
    return switch (_tab) {
      ReportTab.costing => _FutureBody<CostingReport>(
        future: _costing,
        onRetry: () => setState(() => _costing = _repo.fetchCosting(_filter)),
        builder: (r) => _CostingView(report: r),
      ),
      ReportTab.wastage => _FutureBody<WastageReport>(
        future: _wastage,
        onRetry: () => setState(() => _wastage = _repo.fetchWastage(_filter)),
        builder: (r) => _WastageView(report: r),
      ),
      ReportTab.inventory => _FutureBody<InventoryReport>(
        future: _inventory,
        onRetry: () => setState(() => _inventory = _repo.fetchInventory()),
        builder: (r) => _InventoryView(report: r),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const _EyeFlowHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'REPORTS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 36,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: _C.red,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _tabBar(),
                  const SizedBox(height: 14),
                  if (_tab != ReportTab.inventory) ...[
                    _filterBar(),
                    const SizedBox(height: 14),
                  ],
                  _body(),
                ],
              ),
            ),
          ),
          _AskAiButton(onTap: _askAi),
        ],
      ),
    );
  }

  Widget _filterBar() {
    String two(int n) => n.toString().padLeft(2, '0');
    String d(DateTime x) => '${two(x.day)}/${two(x.month)}/${x.year}';
    final border = BoxDecoration(
      border: Border.all(color: _C.lightGrey),
      borderRadius: BorderRadius.circular(6),
    );
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: border,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                key: const ValueKey('report-product'),
                isExpanded: true,
                value: _filter.productId,
                style: const TextStyle(fontSize: 12, color: _C.black),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All products'),
                  ),
                  for (final p in _products)
                    DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) => _applyFilter(
                  id == null
                      ? _filter.allProducts()
                      : _filter.copyWith(productId: id),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: _pickDates,
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: border,
              child: Row(
                children: [
                  const Icon(Icons.date_range, size: 16, color: _C.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${d(_filter.from)} – ${d(_filter.to)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tabBar() {
    Widget button(String label, ReportTab tab) => Expanded(
      child: _TabButton(
        label: label,
        selected: _tab == tab,
        onTap: () => setState(() => _tab = tab),
      ),
    );

    return Row(
      children: [
        button('COSTING', ReportTab.costing),
        const SizedBox(width: 8),
        button('WASTAGE', ReportTab.wastage),
        const SizedBox(width: 8),
        button('INVENTORY', ReportTab.inventory),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tab contents
// ─────────────────────────────────────────────────────────────────────────────
class _CostingView extends StatelessWidget {
  const _CostingView({required this.report});
  final CostingReport report;

  @override
  Widget build(BuildContext context) {
    if (report.noRecipe) {
      return const _SectionBox(
        title: 'Cost breakdown',
        child: _EmptyNote(
          message: 'Cost cannot be calculated. Please configure the Bill of Materials for this product.',
        ),
      );
    }
    final sorted = [...report.ingredients]
      ..sort((a, b) => b.cost.compareTo(a.cost));
    final maxCost = sorted.isEmpty ? 1.0 : sorted.first.cost;
    final missingPrice = report.products.any((p) => p.marginPercent == null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'TOTAL COST (${report.periodLabel})',
                value: _money(report.totalCost),
                dark: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'AVG COST / UNIT',
                value: _money(report.avgCostPerUnit, decimals: 2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Ingredient cost breakdown',
          child: Column(
            children: [
              if (sorted.isEmpty) const _EmptyNote(),
              for (int i = 0; i < sorted.length; i++)
                _BarRow(
                  label: sorted[i].name,
                  labelWidth: 84,
                  value: _money(sorted[i].cost),
                  valueWidth: 64,
                  fraction: sorted[i].cost / maxCost,
                  highlight: i == 0, // biggest cost in red
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Product manufacturing cost',
          child: _ReportTable(
            columns: const [
              _Col('Product', flex: 3),
              _Col('Units', flex: 2, align: Alignment.centerRight),
              _Col('Cost/Unit', flex: 3, align: Alignment.centerRight),
              _Col('Total', flex: 3, align: Alignment.centerRight),
              _Col('Margin', flex: 2, align: Alignment.centerRight),
            ],
            rows: [
              for (final p in report.products)
                [
                  _cell(p.name),
                  _cell(_int(p.units)),
                  _cell(_money(p.costPerUnit, decimals: 2)),
                  _cell(_money(p.totalCost)),
                  _cell(
                    p.marginPercent == null
                        ? 'N/A'
                        : '${p.marginPercent!.toStringAsFixed(1)}%',
                  ),
                ],
            ],
            footer: [
              _cell('TOTAL', red: true),
              _cell(_int(report.totalUnits), red: true),
              _cell(_money(report.avgCostPerUnit, decimals: 2), red: true),
              _cell(_money(report.totalCost), red: true),
              _cell('', red: true),
            ],
          ),
        ),
        if (missingPrice && report.products.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Margin: Not available for products without a selling price. '
            'Please set the selling price for these products.',
            style: TextStyle(fontSize: 11, color: _C.grey),
          ),
        ],
      ],
    );
  }
}

class _WastageView extends StatelessWidget {
  const _WastageView({required this.report});
  final WastageReport report;

  static const _reasonColors = [_C.red, _C.black, _C.grey, _C.lightGrey];

  @override
  Widget build(BuildContext context) {
    final maxPct = report.batches.isEmpty
        ? 1.0
        : report.batches.map((b) => b.percent).reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'WASTAGE RATE',
                value: '${_num(report.ratePercent)}%',
                dark: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'WASTE COST',
                value: _money(report.wasteCost),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Wastage by batch',
          child: Column(
            children: [
              if (report.batches.isEmpty) const _EmptyNote(),
              for (final b in report.batches)
                _BarRow(
                  label: '${b.batchNo} ${b.product}',
                  labelWidth: 116,
                  value: '${_num(b.percent)}%',
                  valueWidth: 44,
                  fraction: b.percent / maxPct,
                  // above the overall wastage rate → red
                  highlight: b.percent > report.ratePercent,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Wastage by stage',
          child: Column(
            children: [
              if (report.stages.isEmpty) const _EmptyNote(),
              for (final st in report.stages)
                _BarRow(
                  label: st.stage,
                  labelWidth: 84,
                  value: '${_int(st.qty)} units',
                  valueWidth: 70,
                  fraction:
                      st.qty /
                      report.stages
                          .map((e) => e.qty)
                          .reduce((a, b) => a > b ? a : b),
                  highlight: st == report.stages.first,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Wastage by reason',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (report.reasons.isEmpty)
                const _EmptyNote()
              else ...[
                Row(
                  children: [
                    for (int i = 0; i < report.reasons.length; i++)
                      Expanded(
                        flex: (report.reasons[i].percent * 10).round(),
                        child: Container(
                          height: 24,
                          color: _reasonColors[i % _reasonColors.length],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final half = c.maxWidth / 2;
                    return Wrap(
                      runSpacing: 8,
                      children: [
                        for (int i = 0; i < report.reasons.length; i++)
                          SizedBox(
                            width: half,
                            child: Row(
                              children: [
                                Container(
                                  width: 11,
                                  height: 11,
                                  color:
                                      _reasonColors[i % _reasonColors.length],
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '${report.reasons[i].name} '
                                    '${_num(report.reasons[i].percent)}%',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Top wasted ingredients',
          child: _ReportTable(
            columns: const [
              _Col('Ingredient', flex: 3),
              _Col('Qty', flex: 2, align: Alignment.centerRight),
              _Col('Cost', flex: 2, align: Alignment.centerRight),
            ],
            rows: [
              for (final w in report.topIngredients)
                [
                  _cell(w.name),
                  _cell('${_num(w.qty)} ${w.unit}'),
                  _cell(_money(w.cost)),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InventoryView extends StatefulWidget {
  const _InventoryView({required this.report});
  final InventoryReport report;

  @override
  State<_InventoryView> createState() => _InventoryViewState();
}

class _InventoryViewState extends State<_InventoryView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final items = widget.report.items
        .where((i) => q.isEmpty || i.name.toLowerCase().contains(q))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'TOTAL ITEMS',
                value: _int(widget.report.totalItems),
                dark: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'LOW STOCK',
                value: _int(widget.report.lowStockCount),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _searchBar(),
        const SizedBox(height: 16),
        _SectionBox(
          title: 'Inventory report',
          child: items.isEmpty
              ? _EmptyNote(
                  message: widget.report.items.isEmpty
                      ? 'No inventory data yet.'
                      : 'No items found.',
                )
              : _ReportTable(
                  columns: const [
                    _Col('Item', flex: 4),
                    _Col('Stock', flex: 3),
                    _Col('Min', flex: 3),
                    _Col('Status', flex: 4),
                  ],
                  rows: [
                    for (final i in items)
                      [
                        _cell(i.name),
                        _cell('${_num(i.stock)} ${i.unit}'),
                        _cell('${_num(i.min)} ${i.unit}'),
                        _StatusBadge(status: i.status),
                      ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _searchBar() {
    return Container(
      height: 50,
      decoration: BoxDecoration(border: Border.all(color: _C.red, width: 2)),
      child: Row(
        children: [
          Container(
            color: _C.red,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: const Text(
              'SEARCH',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Search ingredient or batch...',
                hintStyle: TextStyle(fontSize: 14, color: _C.grey),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Loading / error wrapper
// ─────────────────────────────────────────────────────────────────────────────
class _FutureBody<T> extends StatelessWidget {
  const _FutureBody({
    required this.future,
    required this.builder,
    required this.onRetry,
  });

  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                const Text(
                  'Unable to load this report.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _C.red,
                    side: const BorderSide(color: _C.red, width: 2),
                    shape: const RoundedRectangleBorder(),
                  ),
                  child: const Text('RETRY'),
                ),
              ],
            ),
          );
        }
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 64),
            child: Center(child: CircularProgressIndicator(color: _C.red)),
          );
        }
        return builder(snap.requireData);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reusable widgets
// ─────────────────────────────────────────────────────────────────────────────
class _EyeFlowHeader extends StatelessWidget {
  const _EyeFlowHeader();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              const Expanded(child: Center(child: _EyeFlowWordmark())),
              const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}

class _EyeFlowWordmark extends StatelessWidget {
  const _EyeFlowWordmark();

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: const TextSpan(
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
        children: [
          TextSpan(
            text: 'EYE ',
            style: TextStyle(color: Colors.white),
          ),
          TextSpan(
            text: 'FLOW',
            style: TextStyle(color: Color(0xFFFF1A1A)),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _C.black : Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: _C.black, width: 2.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : _C.black,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    this.dark = false,
  });

  final String label;
  final String value;
  final bool dark; // black card with white text, otherwise white with red value

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: dark ? _C.black : Colors.white,
        border: Border.all(color: _C.black, width: 2.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: dark ? Colors.white : _C.black,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 28,
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: dark ? Colors.white : _C.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Red box with a red title tab attached to its top-left corner.
class _SectionBox extends StatelessWidget {
  const _SectionBox({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: _C.red,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: _C.red, width: 2),
          ),
          child: child,
        ),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.labelWidth,
    required this.value,
    required this.valueWidth,
    required this.fraction,
    required this.highlight,
  });

  final String label;
  final double labelWidth;
  final String value;
  final double valueWidth;
  final double fraction; // 0..1 of the track
  final bool highlight; // red bar instead of black

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Container(height: 12, color: _C.track),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraction.clamp(0.0, 1.0),
                    child: Container(
                      height: 12,
                      color: highlight ? _C.red : _C.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: valueWidth,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({
    this.message =
        'No verified production records found for the selected period.',
  });
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(fontSize: 12, color: _C.grey),
        ),
      ),
    );
  }
}

// ── Table ────────────────────────────────────────────────────────────────────
class _Col {
  const _Col(this.label, {this.flex = 1, this.align = Alignment.centerLeft});
  final String label;
  final int flex;
  final Alignment align;
}

Widget _cell(String text, {bool red = false}) => Text(
  text,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    fontSize: 12,
    fontWeight: red ? FontWeight.w800 : FontWeight.w500,
    color: red ? _C.red : _C.black,
  ),
);

class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.columns, required this.rows, this.footer});

  final List<_Col> columns;
  final List<List<Widget>> rows;
  final List<Widget>? footer; // e.g. the red TOTAL row

  Widget _row(List<Widget> cells, {Color? background, double vPad = 10}) {
    return Container(
      color: background,
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: vPad),
      child: Row(
        children: [
          for (int i = 0; i < columns.length; i++)
            Expanded(
              flex: columns[i].flex,
              child: Align(alignment: columns[i].align, child: cells[i]),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const _EmptyNote();
    return Column(
      children: [
        _row(
          [
            for (final c in columns)
              Text(
                c.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
          background: _C.black,
          vPad: 8,
        ),
        for (int i = 0; i < rows.length; i++)
          _row(rows[i], background: i.isOdd ? _C.zebra : null),
        if (footer != null) _row(footer!),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, fill, border, text) = switch (status) {
      StockStatus.ok => ('OK', Colors.white, _C.black, _C.black),
      StockStatus.low => ('LOW', Colors.white, _C.red, _C.red),
      StockStatus.critical => ('CRITICAL', _C.red, _C.red, Colors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border, width: 1.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: text,
        ),
      ),
    );
  }
}

class _AskAiButton extends StatelessWidget {
  const _AskAiButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: _C.black,
          child: InkWell(
            onTap: onTap,
            child: const SizedBox(
              width: double.infinity,
              height: 56,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'ASK AI ASSISTANT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                  SizedBox(width: 14),
                  Icon(Icons.play_arrow, color: _C.red, size: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
