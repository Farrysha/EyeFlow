import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eyeflow/pages/inventory.dart';
import 'package:eyeflow/theme/app_theme.dart';

import 'inventory_test_data.dart';

void main() {
  testWidgets('Inventory phone layout shows cards and ingredient IDs', (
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
    expect(find.text('Add Ingredient'), findsOneWidget);
    expect(find.text('ING-0001'), findsWidgets);
    expect(find.text('Wheat Flour'), findsWidgets);
    expect(find.text('Ingredient ID'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
