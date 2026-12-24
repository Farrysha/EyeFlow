// EyeFlow — FR-06 Costing and Analytics: test cases.
//
// Covers SRS Table 3.8 (FR-06) AC-01 and AC-02, the "no verified records"
// exception, and NFR-04 (totals match a manual calculation to 2 decimal
// places). The report maths runs on rows shaped like the Supabase response,
// so no network is needed.
//
// Run with:  flutter test test/reports_test.dart

import 'package:eyeflow/data/supabase_reports_repository.dart';
import 'package:eyeflow/pages/reports.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 21);

/// NFR-04: values must match the manual calculation to 2 decimal places.
Matcher _rm(double expected) => closeTo(expected, 0.005);

Map<String, dynamic> _ingredient(
    String name,
    double qty,
    double unitCost, {
      String unit = 'kg',
    }) => {
  'qty_used': qty,
  'ingredients': {
    'name': name,
    'unit_of_measure': unit,
    'current_unit_cost': unitCost,
  },
};

/// One production_logs row as the Supabase query returns it.
Map<String, dynamic> _log({
  required String batch,
  required String product,
  required int produced,
  int wasted = 0,
  String stage = 'Baking',
  String? reason,
  String status = 'Verified',
  required List<Map<String, dynamic>> ingredients,
}) => {
  'batch_no': batch,
  'stage_name': stage,
  'qty_produced': produced,
  'qty_wasted': wasted,
  'wastage_reason': reason,
  'status': status,
  'products': {'product_name': product},
  'production_ingredients': ingredients,
};

/// Manual calculation used across the costing tests:
///   B-1 Cheese Puffs, 100 units: Flour 10 kg × RM 2.50 = 25.00
///                                Sugar  2 kg × RM 3.20 =  6.40  → 31.40
///   B-2 Corn Curls,    50 units: Flour  5 kg × RM 2.50 = 12.50  → 12.50
///   Total RM 43.90 for 150 units → RM 0.29 per unit
List<Map<String, dynamic>> _sampleMonth({double flourCost = 2.50}) => [
  _log(
    batch: 'B-1',
    product: 'Cheese Puffs',
    produced: 100,
    ingredients: [
      _ingredient('Wheat Flour', 10, flourCost),
      _ingredient('Sugar', 2, 3.20),
    ],
  ),
  _log(
    batch: 'B-2',
    product: 'Corn Curls',
    produced: 50,
    ingredients: [_ingredient('Wheat Flour', 5, flourCost)],
  ),
];

void main() {
  group('FR-06 AC-01: cost breakdown from verified records', () {
    test('TC-FR06-01 totals and unit costs match the manual calculation', () {
      final r = SupabaseReportsRepository.buildCosting(
        _sampleMonth(),
        now: _now,
      );

      expect(r.totalCost, _rm(43.90));
      expect(r.totalUnits, 150);
      expect(r.avgCostPerUnit, _rm(0.29));

      final puffs = r.products.firstWhere((p) => p.name == 'Cheese Puffs');
      expect(puffs.totalCost, _rm(31.40));
      expect(puffs.costPerUnit, _rm(0.31));
      final curls = r.products.firstWhere((p) => p.name == 'Corn Curls');
      expect(curls.costPerUnit, _rm(0.25));
    });

    test('TC-FR06-02 each ingredient\'s contribution is shown', () {
      final r = SupabaseReportsRepository.buildCosting(
        _sampleMonth(),
        now: _now,
      );
      final byName = {for (final i in r.ingredients) i.name: i.cost};

      expect(byName['Wheat Flour'], _rm(37.50));
      expect(byName['Sugar'], _rm(6.40));
      expect(byName.values.reduce((a, b) => a + b), _rm(r.totalCost));
    });

    test('TC-FR06-03 Pending and Rejected records are left out', () {
      final rows = [
        ..._sampleMonth(),
        _log(
          batch: 'B-3',
          product: 'Cheese Puffs',
          produced: 999,
          status: 'Pending',
          ingredients: [_ingredient('Wheat Flour', 99, 2.50)],
        ),
        _log(
          batch: 'B-4',
          product: 'Cheese Puffs',
          produced: 999,
          status: 'Rejected',
          ingredients: [_ingredient('Wheat Flour', 99, 2.50)],
        ),
      ];
      final r = SupabaseReportsRepository.buildCosting(rows, now: _now);

      expect(r.totalUnits, 150);
      expect(r.totalCost, _rm(43.90));
    });

    test('TC-FR06-04 the period label is the current month', () {
      final r = SupabaseReportsRepository.buildCosting([], now: _now);
      expect(r.periodLabel, 'DEC');
    });
  });

  group('FR-06 unit cost of a batch recorded at several stages', () {
    // Manual calculation: Prep 10 kg × RM 15 = 150, Packed 100 boxes ×
    // RM 0.50 = 50 → RM 200. 100 units at Prep, 95 finished at Packed.
    List<Map<String, dynamic>> batch({String packed = 'Verified'}) => [
      _log(
        batch: 'B-9',
        product: 'Cheese Puffs',
        produced: 95,
        stage: 'Packed',
        status: packed,
        ingredients: [_ingredient('Box', 100, 0.50, unit: 'pcs')],
      ),
      for (final stage in ['Cooling', 'Baking', 'Mixing'])
        _log(
          batch: 'B-9',
          product: 'Cheese Puffs',
          produced: 100,
          stage: stage,
          ingredients: [],
        ),
      _log(
        batch: 'B-9',
        product: 'Cheese Puffs',
        produced: 100,
        stage: 'Prep',
        ingredients: [_ingredient('Wheat Flour', 10, 15)],
      ),
    ];

    test('TC-FR06-17 units are counted once and every stage\'s cost is kept', () {
      for (final rows in [batch(), batch().reversed.toList()]) {
        final r = SupabaseReportsRepository.buildCosting(rows, now: _now);
        expect(r.totalUnits, 95);
        expect(r.totalCost, _rm(200));
        expect(r.products.single.costPerUnit, _rm(2.11));
      }
    });

    test('TC-FR06-18 a stage still Pending does not count yet', () {
      final r = SupabaseReportsRepository.buildCosting(
        batch(packed: 'Pending'),
        now: _now,
      );
      expect(r.totalUnits, 100);
      expect(r.totalCost, _rm(150));
      expect(r.products.single.costPerUnit, _rm(1.50));
    });

    test('TC-FR06-19 different batches of one product are added together', () {
      final r = SupabaseReportsRepository.buildCosting([
        ...batch(),
        ..._sampleMonth(),
      ], now: _now);
      final puffs = r.products.firstWhere((p) => p.name == 'Cheese Puffs');
      expect(puffs.units, 195);
      expect(puffs.costPerUnit, _rm(1.19)); // 231.40 ÷ 195
    });
  });

  group('FR-06 AC-02: unit cost change is reflected', () {
    test('TC-FR06-05 a new ingredient unit cost recalculates the report', () {
      // Flour goes from RM 2.50 to RM 3.00:
      //   B-1 = 10 × 3.00 + 6.40 = 36.40, B-2 = 5 × 3.00 = 15.00
      final r = SupabaseReportsRepository.buildCosting(
        _sampleMonth(flourCost: 3.00),
        now: _now,
      );

      expect(r.totalCost, _rm(51.40));
      expect(
        r.products.firstWhere((p) => p.name == 'Cheese Puffs').totalCost,
        _rm(36.40),
      );
    });
  });

  group('FR-06 wastage report', () {
    // B-1: 95 good + 5 wasted (Overbaked, Baking)  → 5% of its RM 20.00
    // B-2: 48 good + 2 wasted (Spillage, Mixing)   → 4% of its RM 10.00
    // B-3: 50 good, no waste
    final rows = [
      _log(
        batch: 'B-1',
        product: 'Cheese Puffs',
        produced: 95,
        wasted: 5,
        stage: 'Baking',
        reason: 'Overbaked',
        ingredients: [_ingredient('Wheat Flour', 8, 2.50)],
      ),
      _log(
        batch: 'B-2',
        product: 'Corn Curls',
        produced: 48,
        wasted: 2,
        stage: 'Mixing',
        reason: 'Spillage',
        ingredients: [_ingredient('Corn Grits', 5, 2.00)],
      ),
      _log(
        batch: 'B-3',
        product: 'Corn Curls',
        produced: 50,
        ingredients: [_ingredient('Corn Grits', 5, 2.00)],
      ),
    ];

    test('TC-FR06-06 wastage rate and waste cost match the manual '
        'calculation', () {
      final r = SupabaseReportsRepository.buildWastage(rows);

      // 7 wasted ÷ 200 total = 3.5%; cost 20.00 × 5% + 10.00 × 4% = 1.40
      expect(r.ratePercent, 3.5);
      expect(r.wasteCost, _rm(1.40));
      expect(r.batches.map((b) => b.batchNo), ['B-1', 'B-2']);
      expect(r.batches.first.percent, 5.0);
    });

    test('TC-FR06-07 wastage is grouped by production stage and reason', () {
      final r = SupabaseReportsRepository.buildWastage(rows);

      expect(
        {for (final s in r.stages) s.stage: s.qty},
        {'Baking': 5, 'Mixing': 2},
      );
      expect(
        {for (final x in r.reasons) x.name: x.percent},
        {'Overbaked': 71.4, 'Spillage': 28.6},
      );
    });

    test('TC-FR06-20 a batch with several stages is counted once', () {
      // 98 left after Baking (2 wasted), 95 after Packed (3 wasted):
      // 5 wasted ÷ (95 finished + 5 wasted) = 5%.
      final stages = [
        for (final (stage, produced, wasted) in [
          ('Prep', 100, 0),
          ('Mixing', 100, 0),
          ('Baking', 98, 2),
          ('Cooling', 98, 0),
          ('Packed', 95, 3),
        ])
          _log(
            batch: 'B-9',
            product: 'Cheese Puffs',
            produced: produced,
            wasted: wasted,
            stage: stage,
            reason: wasted > 0 ? 'Overbaked' : null,
            ingredients: [],
          ),
      ];
      for (final order in [stages, stages.reversed.toList()]) {
        final r = SupabaseReportsRepository.buildWastage(order);
        expect(r.ratePercent, 5.0);
        expect(r.batches.single.percent, 5.0);
        expect(
          {for (final s in r.stages) s.stage: s.qty},
          {'Baking': 2, 'Packed': 3},
        );
      }

      // With B-1 to B-3 above: 12 wasted ÷ 300 = 4%.
      final all = SupabaseReportsRepository.buildWastage([...rows, ...stages]);
      expect(all.ratePercent, 4.0);
    });
  });

  group('FR-06 exception: no verified records in the period', () {
    test('TC-FR06-08 an empty period gives zero totals', () {
      final c = SupabaseReportsRepository.buildCosting([], now: _now);
      final w = SupabaseReportsRepository.buildWastage([]);

      expect(c.totalCost, 0);
      expect(c.avgCostPerUnit, 0);
      expect(c.products, isEmpty);
      expect(w.ratePercent, 0);
      expect(w.batches, isEmpty);
    });

    testWidgets('TC-FR06-09 the page shows the "no verified records" message', (
        tester,
        ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ReportsPage(repository: EmptyReportsRepository()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'No verified production records found for the selected period.',
        ),
        findsWidgets,
      );
    });
  });

  group('FR-06 inventory report', () {
    Map<String, dynamic> lot(
        String id,
        String name,
        double qty,
        double par,
        ) => {
      'ingredient_id': id,
      'qty_remaining': qty,
      'ingredients': {'name': name, 'unit_of_measure': 'kg', 'par_level': par},
    };

    test('TC-FR06-10 lots are summed per ingredient and compared with par', () {
      final r = SupabaseReportsRepository.buildInventory([
        lot('I-1', 'Wheat Flour', 15, 20), // 2 lots → 25 kg, OK
        lot('I-1', 'Wheat Flour', 10, 20),
        lot('I-2', 'Sugar', 16, 20), // 80% of par → LOW
        lot('I-3', 'Butter', 5, 20), // 25% of par → CRITICAL
      ]);

      expect(r.totalItems, 3);
      expect(r.lowStockCount, 2);
      final byName = {for (final i in r.items) i.name: i};
      expect(byName['Wheat Flour']!.stock, 25);
      expect(byName['Wheat Flour']!.status, StockStatus.ok);
      expect(byName['Sugar']!.status, StockStatus.low);
      expect(byName['Butter']!.status, StockStatus.critical);
    });

    test('TC-FR06-11 stock at exactly 90% of par counts as OK, like the '
        'Inventory page', () {
      expect(const InventoryItem('Salt', 18, 20, 'kg').status, StockStatus.ok);
      expect(
        const InventoryItem('Salt', 17.9, 20, 'kg').status,
        StockStatus.low,
      );
      expect(const InventoryItem('Salt', 0, 0, 'kg').status, StockStatus.ok);
    });
  });

  group('FR-06 filters, margin and batch cost', () {
    test('TC-FR06-12 profit margin uses the selling price; '
        'no price gives "Not available"', () {
      final rows = _sampleMonth();
      rows[0]['products'] = {
        'product_name': 'Cheese Puffs',
        'selling_price': 0.50,
      };
      final r = SupabaseReportsRepository.buildCosting(rows, now: _now);
      final puffs = r.products.firstWhere((p) => p.name == 'Cheese Puffs');
      final curls = r.products.firstWhere((p) => p.name == 'Corn Curls');
      // cost/unit 31.40 / 100 = 0.314 → margin (0.50 - 0.314) / 0.50 = 37.2%
      expect(puffs.marginPercent, closeTo(37.2, 0.005));
      expect(curls.marginPercent, isNull);
    });

    test('TC-FR06-13 the cost of the batch actually used is preferred over '
        'the current ingredient cost', () {
      final rows = _sampleMonth();
      // B-1's flour came from a lot bought at RM 2.00 (current cost RM 2.50)
      ((rows[0]['production_ingredients'] as List)[0]
      as Map)['ingredient_batch'] = {
        'unit_cost': 2.00,
      };
      final r = SupabaseReportsRepository.buildCosting(rows, now: _now);
      // 10 × 2.00 + 2 × 3.20 + 5 × 2.50 = 38.90
      expect(r.totalCost, _rm(38.90));
    });

    test('TC-FR06-14 the period label follows the chosen date range', () {
      expect(ReportFilter.thisMonth(_now).label, 'DEC');
      final custom = ReportFilter(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 15),
      );
      expect(custom.label, '1/12–15/12');
      final r = SupabaseReportsRepository.buildCosting(
        _sampleMonth(),
        now: _now,
        periodLabel: custom.label,
      );
      expect(r.periodLabel, '1/12–15/12');
    });

    testWidgets('TC-FR06-15 a product without a BOM shows the '
        '"cannot be calculated" message', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: ReportsPage(repository: _NoRecipeRepo())),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Cost cannot be calculated. Please configure the Bill of '
              'Materials for this product.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('TC-FR06-16 tabs at the bottom switch report, and inventory '
        'lists items needing attention first', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: ReportsPage(repository: MockReportsRepository()),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Product manufacturing cost'), findsOneWidget);

      await tester.tap(find.text('Wastage'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Wastage rate'), findsOneWidget);

      await tester.tap(find.text('Inventory'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      double y(String t) => tester.getCenter(find.text(t)).dy;
      expect(y('Yeast'), lessThan(y('Sugar'))); // critical, then low
      expect(y('Sugar'), lessThan(y('Wheat Flour'))); // then OK
    });
  });
}

class _NoRecipeRepo extends EmptyReportsRepository {
  @override
  Future<CostingReport> fetchCosting([ReportFilter? filter]) async =>
      const CostingReport(
        periodLabel: 'DEC',
        ingredients: [],
        products: [],
        noRecipe: true,
      );
}
