import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eyeflow/pages/inventory.dart';
import 'package:eyeflow/services/inventory_store.dart';
import 'package:eyeflow/theme/app_theme.dart';

import 'inventory_test_data.dart';

void main() {
  testWidgets('Inventory page shows stock cards and receive form', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ingredient Inventory'), findsOneWidget);
    expect(find.text('Total Ingredients'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('Wheat Flour'), findsWidgets);
    expect(find.text('42 sacks'), findsOneWidget);
    expect(find.text('In Stock'), findsWidgets);
    expect(find.text('Fine White Sugar'), findsWidgets);
    expect(find.text('18 sacks'), findsOneWidget);
    expect(find.text('Palm Cooking Oil'), findsWidgets);
    expect(find.text('6 tins'), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
    expect(find.text('Unsalted Butter'), findsWidgets);
    expect(find.text('8 blocks'), findsOneWidget);
    expect(find.text('Add Ingredient'), findsOneWidget);
    expect(find.text('Scan Supplier Invoice (OCR)'), findsOneWidget);

    await tester.tap(find.text('Scan Supplier Invoice (OCR)'));
    await tester.pumpAndSettle();
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Choose image'), findsOneWidget);
    expect(find.text('Enter manually'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Ingredient'));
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

    expect(find.text('Total Ingredients'), findsOneWidget);
    expect(find.text('5'), findsWidgets);
    expect(find.text('Yeast'), findsWidgets);
    expect(find.textContaining('BT-004'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Remove Fine White Sugar DRY-SGR-50'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Fine White Sugar DRY-SGR-50'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Fine White Sugar?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Fine White Sugar'), findsNothing);
    expect(find.text('Total Ingredients'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
  });

  testWidgets('Receive form accepts litres, RM prices, and supplier details', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Ingredient'));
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

    expect(find.text('Fresh Milk'), findsWidgets);
    expect(find.text('25 Litres'), findsOneWidget);
    await tester.tap(find.byTooltip('View Fresh Milk MLK-025'));
    await tester.pumpAndSettle();
    expect(find.text('RM 6.50 / litre'), findsOneWidget);
    expect(find.text('RM 162.50'), findsOneWidget);
    expect(find.text('10 Litres'), findsOneWidget);
    expect(find.text('Chiller A'), findsOneWidget);
    expect(find.text('ABC Dairy Supplier'), findsOneWidget);
  });

  testWidgets('Existing stock can be edited and reduced', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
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
    await tester.tap(find.byTooltip('View Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();
    expect(find.text('Warehouse C'), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
  });

  testWidgets('Same product lots stay together and quantity can be adjusted', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Increase Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();
    expect(find.text('43 sacks'), findsOneWidget);

    await tester.tap(find.byTooltip('Decrease Wheat Flour DRY-FLR-25'));
    await tester.pumpAndSettle();
    expect(find.text('42 sacks'), findsOneWidget);

    await tester.tap(find.text('Add Ingredient'));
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

    expect(find.textContaining('FLR-NEW'), findsOneWidget);
    expect(find.textContaining('DRY-FLR-25'), findsWidgets);
    expect(find.text('4'), findsWidgets);
  });

  testWidgets('Inventory starts empty when no stock is stored', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: MemoryInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No ingredients in stock yet.'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    expect(find.text('Wheat Flour'), findsNothing);
  });

  testWidgets('Search and status filters update the visible ingredients', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Search by ingredient name or ID'),
      'ING-0001',
    );
    await tester.pumpAndSettle();
    expect(find.text('Wheat Flour'), findsWidgets);
    expect(find.text('Palm Cooking Oil'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Palm Cooking Oil'), findsWidgets);

    await tester.tap(find.text('All Ingredients'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low Stock').last);
    await tester.pumpAndSettle();
    expect(find.text('Palm Cooking Oil'), findsWidgets);
    expect(find.text('Unsalted Butter'), findsWidgets);
    expect(find.text('Wheat Flour'), findsNothing);
  });

  testWidgets('Category filter lists built-in categories including Others', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: InventoryPage(store: sampleInventoryStore()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add category'), findsNothing);

    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    expect(find.text('Spices'), findsWidgets);
    expect(find.text('Dairy'), findsWidgets);
    expect(find.text('Others'), findsWidgets);
    await tester.tap(find.text('Dairy').last);
    await tester.pumpAndSettle();
    expect(find.text('Unsalted Butter'), findsWidgets);
    expect(find.text('Wheat Flour'), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All categories').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Ingredient'));
    await tester.pumpAndSettle();
    expect(find.text('Add new category'), findsNothing);
    await tester.tap(find.text('Dry Ingredients').last);
    await tester.pumpAndSettle();
    expect(find.text('Others'), findsWidgets);
    await tester.tap(find.text('Others').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Ingredient'), 'Paprika');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '4');
    await tester.enterText(find.widgetWithText(TextField, 'Batch / Lot'), 'SPC-004');
    await tester.enterText(
      find.widgetWithText(TextField, 'Storage Location'),
      'Spice Rack',
    );
    await tester.ensureVisible(find.text('Save receipt'));
    await tester.tap(find.text('Save receipt'));
    await tester.pumpAndSettle();

    expect(find.text('Paprika'), findsWidgets);
    expect(find.text('Others'), findsWidgets);
  });
}
