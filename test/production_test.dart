// EyeFlow — FR-02 Production Tracking: test cases.
//
// Covers SRS Table 3.4 (FR-02) AC-01 and AC-03, the exception flows, and the
// offline queue the page relies on (FR-07). No device, network or Supabase:
// the repository below fakes the server.
//
// Not covered here: AC-02 ("consumption exceeds the remaining batch quantity")
// – the page does not pick ingredient batches yet, so there is nothing to test.
//
// Run with:  flutter test test/production_test.dart

import 'dart:io';

import 'package:eyeflow/data/production_repository.dart';
import 'package:eyeflow/models/models.dart';
import 'package:eyeflow/pages/production.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Products, ingredients and recipes in memory; [send] plays the server.
class FakeProductionRepository extends ProductionRepository {
  FakeProductionRepository();

  bool online = true;
  bool serverRejects = false;
  final sent = <Map<String, dynamic>>[];

  @override
  Future<List<Product>> loadProducts() async => [
    Product('P-1', 'Cheese Puffs'),
    Product('P-2', 'Corn Curls'), // has no BOM recipe
  ];

  @override
  Future<List<Ingredient>> loadIngredients() async => [
    Ingredient('I-1', 'Wheat Flour', 'kg'),
    Ingredient('I-2', 'Sugar', 'kg'),
  ];

  @override
  Future<Map<String, List<BomLine>>> loadBom() async => {
    'P-1': [
      BomLine(ingredientId: 'I-1', stage: 'Prep', qtyPerUnit: 0.1),
      BomLine(ingredientId: 'I-2', stage: 'Mixing', qtyPerUnit: 0.02),
    ],
  };

  @override
  Future<void> send(Map<String, dynamic> payload) async {
    if (!online) throw const SocketException('No internet');
    if (serverRejects) {
      throw const PostgrestException(message: 'duplicate key value');
    }
    sent.add(payload);
  }
}

ProductionSubmission _record(String batchNo) => ProductionSubmission(
  batchNo: batchNo,
  productId: 'P-1',
  stage: 'Baking',
  outputQty: 100,
  wastedQty: 4,
  wastageReason: 'Overbaked',
  ingredients: {'I-1': 10, 'I-2': 2},
);

// ── page helpers ─────────────────────────────────────────────────────────────
Future<FakeProductionRepository> _openPage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final repo = FakeProductionRepository();
  await tester.pumpWidget(MaterialApp(home: ProductionPage(repository: repo)));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _selectProduct(WidgetTester tester, String name) async {
  await tester.tap(find.byType(DropdownButton<Product>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

Future<void> _enterOutput(WidgetTester tester, String value) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'e.g. 120 units'),
    value,
  );
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  // Clear any earlier message so it cannot cover the button or be mistaken
  // for the result of this submit.
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      .removeCurrentSnackBar();
  await tester.pumpAndSettle();
  await tester.tap(find.text('Submit Production Record'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('FR-02 AC-01: submit a valid production entry', () {
    testWidgets('TC-FR02-01 record is sent and confirmed as Pending', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);

      expect(repo.sent, hasLength(1));
      final log = repo.sent.single['log'] as Map<String, dynamic>;
      expect(log['product_id'], 'P-1');
      expect(log['qty_produced'], 120);
      expect(log['stage_name'], 'Prep');
      expect(
        find.textContaining('submitted. Status: Pending.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'TC-FR02-02 BOM suggests ingredient quantities for the output',
          (tester) async {
        final repo = await _openPage(tester);
        await _selectProduct(tester, 'Cheese Puffs');
        await _enterOutput(tester, '120');

        // Wheat Flour 0.1 kg/unit × 120 = 12, Sugar 0.02 × 120 = 2.4
        expect(find.widgetWithText(TextField, '12'), findsOneWidget);
        expect(find.widgetWithText(TextField, '2.4'), findsOneWidget);

        await _submit(tester);
        final ingredients = repo.sent.single['ingredients'] as List;
        expect(ingredients, [
          {'ingredient_id': 'I-1', 'qty_used': 12.0},
          {'ingredient_id': 'I-2', 'qty_used': 2.4},
        ]);
      },
    );
  });

  group('FR-02 AC-03: device offline', () {
    testWidgets('TC-FR02-03 entry is saved on the device and confirmed', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      repo.online = false;
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect((await repo.syncQueue()).waiting, 1); // still offline: kept
      expect(
        find.text(
          'Saved on this device. The record will sync automatically when the connection returns.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Offline mode: 1 record(s) pending sync.'),
        findsOneWidget,
      );
    });
  });

  group('FR-02 exception flows', () {
    testWidgets('TC-FR02-04 empty required fields are refused', (tester) async {
      final repo = await _openPage(tester);
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect(
        find.text('Please complete all required production fields.'),
        findsOneWidget,
      );
    });

    testWidgets('TC-FR02-05 zero output quantity is refused', (tester) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '0');
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect(
        find.text('Please enter a value greater than zero.'),
        findsOneWidget,
      );
    });

    testWidgets('TC-FR02-06 product without a BOM recipe is refused', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Corn Curls');
      await _enterOutput(tester, '50');
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect(
        find.text(
          'No recipe found for this product. Please configure the Bill of Materials first.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('TC-FR02-07 wastage without a reason is refused', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 5 units'),
        '5',
      );
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect(find.text('Please select a wastage reason.'), findsOneWidget);
    });
  });

  group('FR-02 record format', () {
    test('TC-FR02-08 batch number is auto-assigned as PRD-YYYYMMDD-XXXX', () {
      final no = ProductionRepository.newBatchNo(DateTime(2026, 12, 21));
      expect(no, matches(RegExp(r'^PRD-20261221-[A-Z2-9]{4}$')));
      expect(ProductionRepository.newBatchNo(), isNot(no));
    });

    test('TC-FR02-09 payload uses PRODUCTION_LOG column names and '
        'survives a save/load from the offline queue', () {
      final original = _record('PRD-20261221-AAAA');
      final payload = original.toPayload();
      final log = payload['log'] as Map<String, dynamic>;

      expect(log.keys, containsAll(['prod_log_id', 'stage_name']));
      expect(log.keys, containsAll(['qty_produced', 'qty_wasted']));
      expect(log.containsKey('status'), isFalse); // server sets "Pending"

      final restored = ProductionSubmission.fromPayload(payload);
      expect(restored.id, original.id);
      expect(restored.outputQty, 100);
      expect(restored.ingredients, {'I-1': 10.0, 'I-2': 2.0});
    });
  });

  group('FR-02 / FR-07 offline queue', () {
    test(
      'TC-FR02-10 queued records are sent in creation order on reconnect',
          () async {
        final repo = FakeProductionRepository()..online = false;
        await repo.submit(_record('PRD-1'));
        await repo.submit(_record('PRD-2'));

        repo.online = true;
        final result = await repo.syncQueue();

        expect(result.sent, 2);
        expect(result.waiting, 0);
        expect(repo.sent.map((p) => (p['log'] as Map)['batch_no']), [
          'PRD-1',
          'PRD-2',
        ]);
      },
    );

    test(
      'TC-FR02-11 a record the server rejects stays on the device, flagged',
          () async {
        final repo = FakeProductionRepository()..online = false;
        await repo.submit(_record('PRD-1'));

        repo
          ..online = true
          ..serverRejects = true;
        final result = await repo.syncQueue();

        expect(result.newlyFlagged, 1);
        expect(result.flagged, 1);
        final flagged = await repo.flaggedRecords();
        expect(flagged.single.$1.batchNo, 'PRD-1');
        expect(flagged.single.$2, contains('duplicate'));
      },
    );
  });
}
