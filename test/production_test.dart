// EyeFlow — FR-02 Production Tracking: test cases.
//
// Covers SRS Table 3.4 (FR-02) AC-01 and AC-03, the exception flows, and the
// offline queue the page relies on (FR-07). No device, network or Supabase:
// the repository below fakes the server.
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

  /// Lots in stock. Flour lot F-OLD has expired; tests swap these as needed.
  Map<String, List<IngredientLot>> lots = {
    'I-1': [
      IngredientLot(
        id: 'B-F1',
        ingredientId: 'I-1',
        lotNumber: 'F-001',
        qtyRemaining: 50,
        expiryDate: DateTime.now().add(const Duration(days: 30)),
      ),
    ],
    'I-2': [
      const IngredientLot(
        id: 'B-S1',
        ingredientId: 'I-2',
        lotNumber: 'S-001',
        qtyRemaining: 10,
      ),
    ],
  };

  @override
  Future<Map<String, List<IngredientLot>>> loadBatches() async => lots;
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

  /// Records sent so far act as the Pending records in Supabase.
  @override
  Future<List<WorkInProgressItem>> loadWorkInProgress(String stage) async =>
      ProductionRepository.stillAtStage(
        [
          for (final p in sent.reversed)
            if ((p['log'] as Map)['stage_name'] == stage)
              WorkInProgressItem(
                batchNo: (p['log'] as Map)['batch_no'],
                productId: (p['log'] as Map)['product_id'],
                stage: stage,
                productName: 'Cheese Puffs',
                qtyProduced: (p['log'] as Map)['qty_produced'],
                status: 'Pending',
                loggedAt: DateTime(2026, 12, 21, 9, 5),
              ),
        ],
        [
          for (final p in sent)
            ((p['log'] as Map)['batch_no'], (p['log'] as Map)['stage_name']),
        ],
      );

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
Future<FakeProductionRepository> _openPage(
    WidgetTester tester, {
      FakeProductionRepository? repo,
    }) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  repo ??= FakeProductionRepository();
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

Future<void> _advance(WidgetTester tester) async {
  await tester.tap(find.text('Advance Stage'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Advance'));
  await tester.pumpAndSettle();
}

/// Switches the tab at the bottom: 'Record' or 'In progress'.
Future<void> _openTab(WidgetTester tester, String label) async {
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      .removeCurrentSnackBar();
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Taps the Continue button of the batch in the work-in-progress list.
Future<void> _continueTo(WidgetTester tester, String stage) async {
  await _openTab(tester, 'In progress');
  final button = find.text('Continue to $stage');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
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
        await _advance(tester); // Mixing: the recipe adds Sugar
        await _enterOutput(tester, '120');

        // Wheat Flour 0.1 kg/unit × 120 = 12, Sugar 0.02 × 120 = 2.4
        expect(find.widgetWithText(TextField, '12'), findsOneWidget);
        expect(find.widgetWithText(TextField, '2.4'), findsOneWidget);

        await _submit(tester);
        final ingredients = repo.sent.single['ingredients'] as List;
        expect(ingredients, [
          {'ingredient_id': 'I-1', 'qty_used': 12.0, 'ing_batch_id': 'B-F1'},
          {'ingredient_id': 'I-2', 'qty_used': 2.4, 'ing_batch_id': 'B-S1'},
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

  group('FR-02 AC-02: ingredient batches', () {
    testWidgets('TC-FR02-12 using more than the batch has left is refused', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      // Sugar 0.02 kg × 600 = 12 kg, but lot S-001 has only 10 kg left
      await _advance(tester); // Mixing: the recipe adds Sugar
      await _enterOutput(tester, '600');
      await _submit(tester);

      expect(repo.sent, isEmpty);
      expect(
        find.text('Insufficient quantity in the selected ingredient batch.'),
        findsOneWidget,
      );
    });

    testWidgets('TC-FR02-13 an expired batch asks for confirmation first', (
        tester,
        ) async {
      final repo = FakeProductionRepository()
        ..lots['I-1'] = [
          IngredientLot(
            id: 'B-F0',
            ingredientId: 'I-1',
            lotNumber: 'F-OLD',
            qtyRemaining: 50,
            expiryDate: DateTime(2026, 1, 15),
          ),
        ];
      await _openPage(tester, repo: repo);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);

      expect(
        find.text(
          'This batch expired on 15/01/2026. Confirm to proceed or select another batch.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Select another batch'));
      await tester.pumpAndSettle();
      expect(repo.sent, isEmpty);

      await _submit(tester);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(repo.sent, hasLength(1));
    });

    testWidgets('TC-FR02-14 the soonest-expiring batch is picked by default', (
        tester,
        ) async {
      final soon = DateTime.now().add(const Duration(days: 5));
      final repo = FakeProductionRepository()
        ..lots['I-1'] = [
          IngredientLot(
            id: 'B-SOON',
            ingredientId: 'I-1',
            lotNumber: 'F-SOON',
            qtyRemaining: 40,
            expiryDate: soon,
          ),
          IngredientLot(
            id: 'B-LATER',
            ingredientId: 'I-1',
            lotNumber: 'F-LATER',
            qtyRemaining: 40,
            expiryDate: soon.add(const Duration(days: 60)),
          ),
        ];
      await _openPage(tester, repo: repo);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');

      expect(find.textContaining('Lot F-SOON'), findsOneWidget);
      await _submit(tester);
      final flour = (repo.sent.single['ingredients'] as List).first as Map;
      expect(flour['ing_batch_id'], 'B-SOON');
    });

    testWidgets('TC-FR02-15 an ingredient with no stock cannot be submitted', (
        tester,
        ) async {
      final repo = FakeProductionRepository()..lots.remove('I-2');
      await _openPage(tester, repo: repo);
      await _selectProduct(tester, 'Cheese Puffs');
      await _advance(tester); // Mixing: the recipe adds Sugar
      await _enterOutput(tester, '120');

      expect(
        find.text(
          'No stock for this ingredient. Receive it in Inventory first.',
        ),
        findsOneWidget,
      );
      await _submit(tester);
      expect(repo.sent, isEmpty);
      expect(
        find.text('Please complete all required production fields.'),
        findsOneWidget,
      );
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

  group('FR-02 production stage: confirm and undo', () {
    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('TC-FR02-17 Advance Stage asks first; Cancel changes nothing', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await tapText(tester, 'Advance Stage');
      expect(find.text('Advance to Mixing?'), findsOneWidget);

      await tapText(tester, 'Cancel');
      expect(find.text('Advance to Mixing?'), findsNothing);

      // Tapping outside the dialog counts as Cancel too
      await tapText(tester, 'Advance Stage');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Advance to Mixing?'), findsNothing);

      expect(find.textContaining('Undo:'), findsNothing); // still at Prep

      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);
      expect((repo.sent.single['log'] as Map)['stage_name'], 'Prep');
    });

    testWidgets('TC-FR02-18 confirming submits the record at the next stage', (
        tester,
        ) async {
      final repo = await _openPage(tester);
      await tapText(tester, 'Advance Stage');
      await tapText(tester, 'Advance');
      expect(find.text('Undo: back to Prep'), findsOneWidget);

      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);
      expect((repo.sent.single['log'] as Map)['stage_name'], 'Mixing');
    });

    testWidgets('TC-FR02-19 Undo goes back one stage at a time, also from the '
        'final stage', (tester) async {
      final repo = await _openPage(tester);
      for (var i = 0; i < 4; i++) {
        await tapText(tester, 'Advance Stage');
        await tapText(tester, 'Advance');
      }
      expect(find.text('Final Stage Reached'), findsOneWidget);

      for (final stage in ['Cooling', 'Baking', 'Mixing', 'Prep']) {
        await tapText(tester, 'Undo: back to $stage');
        expect(find.text('Undo: back to $stage'), findsNothing);
      }
      expect(find.textContaining('Undo:'), findsNothing);

      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);
      expect((repo.sent.single['log'] as Map)['stage_name'], 'Prep');
    });
  });

  group('FR-02 output: work-in-progress list', () {
    testWidgets(
      'TC-FR02-16 after submitting, the record appears in the stage\'s '
          'work-in-progress list as Pending',
          (tester) async {
        final repo = await _openPage(tester);
        await _openTab(tester, 'In progress');
        expect(find.text('Work in progress · Prep'), findsOneWidget);
        expect(find.text('No batches at this stage.'), findsOneWidget);

        await _openTab(tester, 'Record');
        await _selectProduct(tester, 'Cheese Puffs');
        await _enterOutput(tester, '120');
        await _submit(tester);
        await _openTab(tester, 'In progress');

        final batchNo = (repo.sent.single['log'] as Map)['batch_no'];
        expect(find.textContaining('$batchNo · Cheese Puffs'), findsOneWidget);
        expect(find.textContaining('120 units ·'), findsOneWidget);
        expect(find.text('No batches at this stage.'), findsNothing);
      },
    );

    testWidgets('TC-FR02-20 the list can show another stage without changing '
        'the form', (tester) async {
      final repo = await _openPage(tester);
      await _openTab(tester, 'In progress');
      final mixing = find.byKey(const ValueKey('wip-Mixing'));
      await tester.ensureVisible(mixing);
      await tester.pumpAndSettle();
      await tester.tap(mixing);
      await tester.pumpAndSettle();
      expect(find.text('Work in progress · Mixing'), findsOneWidget);

      await _openTab(tester, 'Record');
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);
      expect((repo.sent.single['log'] as Map)['stage_name'], 'Prep');
    });
  });

  group('FR-02 continue a batch at its next stage', () {
    Future<FakeProductionRepository> submitPrep(WidgetTester tester) async {
      final repo = await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '120');
      await _submit(tester);
      return repo;
    }

    Map log(FakeProductionRepository repo, int i) => repo.sent[i]['log'] as Map;

    testWidgets('TC-FR02-21 the next record keeps the batch number and takes '
        'only the new stage\'s ingredients', (tester) async {
      final repo = await submitPrep(tester);
      expect(
        [for (final i in repo.sent[0]['ingredients']) i['ingredient_id']],
        ['I-1'], // Flour belongs to Prep
      );

      await _continueTo(tester, 'Mixing');
      expect(
        find.text('Continuing from Prep, which recorded 120 units.'),
        findsOneWidget,
      );
      // cannot go back into a stage that was already submitted
      expect(find.textContaining('Undo:'), findsNothing);

      await _submit(tester);
      expect(repo.sent, hasLength(2));
      expect(log(repo, 1)['batch_no'], log(repo, 0)['batch_no']);
      expect(log(repo, 1)['prod_log_id'], isNot(log(repo, 0)['prod_log_id']));
      expect(log(repo, 1)['stage_name'], 'Mixing');
      expect(log(repo, 1)['qty_produced'], 120);
      expect(
        [for (final i in repo.sent[1]['ingredients']) i['ingredient_id']],
        ['I-2'], // Sugar belongs to Mixing; Flour is not taken again
      );
    });

    testWidgets('TC-FR02-22 a batch goes through every stage, including ones '
        'without ingredients, and leaves the earlier lists', (tester) async {
      final repo = await submitPrep(tester);
      for (final stage in ['Mixing', 'Baking', 'Cooling', 'Packed']) {
        await _continueTo(tester, stage);
        await _submit(tester);
      }
      expect([
        for (var i = 0; i < 5; i++) log(repo, i)['stage_name'],
      ], productionStages);
      expect({for (var i = 0; i < 5; i++) log(repo, i)['batch_no']}.length, 1);
      await _openTab(tester, 'In progress');
      expect(find.text('Work in progress · Packed'), findsOneWidget);
      expect(find.textContaining('Continue to'), findsNothing); // Packed: done
      expect(await repo.loadWorkInProgress('Prep'), isEmpty);
    });

    testWidgets('TC-FR02-23 Continue asks before clearing a form in use, and '
        'can be left for a new batch', (tester) async {
      final repo = await submitPrep(tester);
      final first = log(repo, 0)['batch_no'];
      await _enterOutput(tester, '55');
      await _continueTo(tester, 'Mixing');
      expect(find.text('Clear the current form?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _openTab(tester, 'Record');
      expect(find.widgetWithText(TextField, '55'), findsOneWidget);

      await _continueTo(tester, 'Mixing');
      await tester.tap(find.text('Clear and continue'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, first), findsOneWidget);

      await tester.tap(find.text('Start a new batch instead'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, first), findsNothing);
      expect(find.textContaining('Continuing from'), findsNothing);
    });

    testWidgets('TC-FR02-24 continuing offline queues the record and takes '
        'the batch off the list', (tester) async {
      final repo = await submitPrep(tester);
      repo.online = false;
      await _continueTo(tester, 'Mixing');
      await _submit(tester);
      expect(repo.sent, hasLength(1));
      await _openTab(tester, 'In progress');
      expect(find.text('No batches at this stage.'), findsOneWidget);

      repo.online = true;
      await repo.syncQueue();
      expect(log(repo, 1)['batch_no'], log(repo, 0)['batch_no']);
      expect(log(repo, 1)['stage_name'], 'Mixing');
    });

    testWidgets('TC-FR02-25 a new batch first recorded at Mixing includes the '
        'Prep ingredients; Undo removes Mixing\'s again', (tester) async {
      await _openPage(tester);
      await _selectProduct(tester, 'Cheese Puffs');
      await _enterOutput(tester, '100');
      expect(find.text('Sugar'), findsNothing);
      await _advance(tester);
      expect(find.text('Wheat Flour'), findsOneWidget);
      expect(find.text('Sugar'), findsOneWidget);
      expect(find.widgetWithText(TextField, '2'), findsOneWidget);
      await tester.tap(find.text('Undo: back to Prep'));
      await tester.pumpAndSettle();
      expect(find.text('Sugar'), findsNothing);
    });
  });

  group('UI-04 layout', () {
    testWidgets('TC-FR02-26 stage, Submit and tabs stay in place while the '
        'form scrolls', (tester) async {
      tester.view.physicalSize = const Size(860, 1280); // short phone
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: ProductionPage(repository: FakeProductionRepository()),
        ),
      );
      await tester.pumpAndSettle();
      await _selectProduct(tester, 'Cheese Puffs');
      final fixed = [
        find.text('Advance Stage'),
        find.text('Submit Production Record'),
        find.text('In progress'),
      ];
      final before = [for (final f in fixed) tester.getCenter(f)];
      final title = tester.getCenter(find.text('Batch Detail'));
      await tester.drag(find.text('Batch Detail'), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('Batch Detail')).dy,
        lessThan(title.dy),
      );
      expect([for (final f in fixed) tester.getCenter(f)], before);
    });

    testWidgets('TC-FR02-27 the wastage reason is asked only when there is '
        'wastage', (tester) async {
      await _openPage(tester);
      expect(find.text('Wastage Reason'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. 5 units'),
        '5',
      );
      await tester.pumpAndSettle();
      expect(find.text('Wastage Reason'), findsOneWidget);
    });
  });
}
