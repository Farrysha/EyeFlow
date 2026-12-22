import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eyeflow/pages/inventory.dart';
import 'package:eyeflow/services/inventory_store.dart';

import 'inventory_test_data.dart';

void main() {
  testWidgets('Inventory page shows stock cards and receive form', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: sampleInventoryStore())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Total ingredients'), findsOneWidget);
    expect(find.text('4 Item'), findsOneWidget);
    expect(find.text('2 Item'), findsOneWidget);
    expect(find.text('Wheat Flour (25kg sacks) · DRY-FLR-25'), findsOneWidget);
    expect(find.text('42 sacks'), findsOneWidget);
    expect(find.text('In Stock'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Fine White Sugar (50kg sacks) · DRY-SGR-50'),
      200,
    );
    expect(find.text('Fine White Sugar (50kg sacks) · DRY-SGR-50'), findsOneWidget);
    expect(find.text('18 sacks'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Palm Cooking Oil (17kg tins) · OIL-PLM-17'),
      200,
    );
    expect(find.text('Palm Cooking Oil (17kg tins) · OIL-PLM-17'), findsOneWidget);
    expect(find.text('6 tins'), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Unsalted Butter (250g blocks) · DRY-BTR-250'),
      200,
    );
    expect(find.text('Unsalted Butter (250g blocks) · DRY-BTR-250'), findsOneWidget);
    expect(find.text('8 blocks'), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
    expect(find.text('Receive Ingredients'), findsOneWidget);
    expect(find.text('Scan Supplier Invoice (OCR)'), findsOneWidget);

    await tester.tap(find.text('Scan Supplier Invoice (OCR)'));
    await tester.pumpAndSettle();
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Choose image'), findsOneWidget);
    expect(find.text('Enter manually'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Receive Ingredients'));
    await tester.pumpAndSettle();

    expect(find.text('Save receipt'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Ingredient'), 'Yeast');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '8');
    await tester.enterText(find.widgetWithText(TextField, 'Batch / Lot'), 'BT-004');
    await tester.enterText(
      find.widgetWithText(TextField, 'Storage Location'),
      'Cold Room',
    );
    await tester.ensureVisible(find.text('Save receipt'));
    await tester.tap(find.text('Save receipt'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Total ingredients'), -200);
    expect(find.text('5 Item'), findsOneWidget);
    expect(find.text('3 Item'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Yeast · BT-004'), 200);
    expect(find.text('Yeast · BT-004'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Remove Fine White Sugar DRY-SGR-50'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Fine White Sugar DRY-SGR-50'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Fine White Sugar?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Fine White Sugar (50kg sacks) · DRY-SGR-50'), findsNothing);
    await tester.scrollUntilVisible(find.text('Total ingredients'), -200);
    expect(find.text('4 Item'), findsOneWidget);
    expect(find.text('3 Item'), findsOneWidget);
  });

  testWidgets('Receive form accepts litres, RM prices, and supplier details', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: sampleInventoryStore())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receive Ingredients'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Ingredient'), 'Fresh Milk');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '25');
    await tester.enterText(find.widgetWithText(TextField, 'Unit'), 'Litres');
    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum stock'),
      '10 litres',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Price per unit'),
      'RM 6.50 / litre',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Batch / Lot'), 'MLK-025');
    await tester.enterText(
      find.widgetWithText(TextField, 'Storage Location'),
      'Chiller A',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Supplier'),
      'ABC Dairy Supplier',
    );
    expect(find.text('Product image (optional)'), findsOneWidget);
    expect(find.text('Upload image'), findsOneWidget);
    await tester.ensureVisible(find.text('Save receipt'));
    await tester.tap(find.text('Save receipt'));
    await tester.pumpAndSettle();

    expect(find.text('Fresh Milk · MLK-025'), findsOneWidget);
    expect(find.text('25 Litres'), findsOneWidget);
    expect(find.text('RM 6.50 / litre'), findsOneWidget);
    expect(find.text('RM 162.50'), findsOneWidget);
    expect(find.text('10 Litres'), findsOneWidget);
    expect(find.text('Chiller A'), findsOneWidget);
    expect(find.text('ABC Dairy Supplier'), findsOneWidget);
    expect(find.text('In Stock'), findsWidgets);
  });

  testWidgets('Existing stock can be edited and reduced', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: sampleInventoryStore())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Ingredient'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Product image (optional)'), findsOneWidget);
    expect(find.text('Upload image'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '30');
    await tester.enterText(
      find.widgetWithText(TextField, 'Storage Location'),
      'Warehouse C',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Wheat Flour updated.'), findsOneWidget);
    expect(find.text('30 sacks'), findsOneWidget);
    expect(find.text('42 sacks'), findsNothing);
    expect(find.text('Warehouse C'), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
  });

  testWidgets('Same product lots stay together and quantity can be adjusted', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: sampleInventoryStore())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Increase Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();
    expect(find.text('43 sacks'), findsOneWidget);

    await tester.tap(find.byTooltip('Decrease Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();
    expect(find.text('42 sacks'), findsOneWidget);

    await tester.tap(find.text('Receive Ingredients'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Ingredient'),
      'Wheat Flour',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '5');
    await tester.enterText(find.widgetWithText(TextField, 'Unit'), 'sacks');
    await tester.enterText(find.widgetWithText(TextField, 'Batch / Lot'), 'FLR-NEW');
    await tester.enterText(
      find.widgetWithText(TextField, 'Storage Location'),
      'Warehouse A',
    );
    await tester.ensureVisible(find.text('Save receipt'));
    await tester.tap(find.text('Save receipt'));
    await tester.pumpAndSettle();

    final originalLot = tester.getTopLeft(
      find.text('Wheat Flour (25kg sacks) · DRY-FLR-25'),
    );
    final newLot = tester.getTopLeft(find.text('Wheat Flour · FLR-NEW'));
    final oil = tester.getTopLeft(
      find.text('Palm Cooking Oil (17kg tins) · OIL-PLM-17'),
    );
    expect(newLot.dy, lessThan(originalLot.dy));
    expect(originalLot.dy, lessThan(oil.dy));
    expect(find.text('4 Item'), findsOneWidget);
  });

  testWidgets('Inventory starts empty when no stock is stored', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: MemoryInventoryStore())),
    );
    await tester.pumpAndSettle();

    expect(find.text('No ingredients in stock yet.'), findsOneWidget);
    expect(find.text('0 Item'), findsNWidgets(2));
    expect(find.text('Wheat Flour (25kg sacks) · DRY-FLR-25'), findsNothing);
  });
}
