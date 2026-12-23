import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eyeflow/models/invoice_scan.dart';
import 'package:eyeflow/models/stock_receive.dart';
import 'package:eyeflow/pages/invoice_review.dart';
import 'package:eyeflow/pages/inventory.dart';
import 'package:eyeflow/utils/ingredient_match.dart';
import 'package:eyeflow/utils/pack_size.dart';
import 'package:eyeflow/utils/stock_value.dart';

import 'inventory_test_data.dart';

final _sampleStock = [
  StockMatchTarget(
    name: 'Wheat Flour',
    quantity: 42,
    unit: 'sacks',
    packLabel: '25kg sacks',
    batchLot: 'DRY-FLR-25',
    expiry: DateTime(2027, 6, 20),
  ),
  StockMatchTarget(
    name: 'Palm Cooking Oil',
    quantity: 6,
    unit: 'tins',
    packLabel: '17kg tins',
    batchLot: 'OIL-PLM-17',
    expiry: DateTime(2027, 3, 15),
  ),
  StockMatchTarget(
    name: 'Fine White Sugar',
    quantity: 18,
    unit: 'sacks',
    packLabel: '50kg sacks',
    batchLot: 'DRY-SGR-50',
    expiry: DateTime(2027, 8, 10),
  ),
  StockMatchTarget(
    name: 'Unsalted Butter',
    quantity: 8,
    unit: 'blocks',
    packLabel: '250g blocks',
    batchLot: 'DRY-BTR-250',
    expiry: DateTime(2027, 1, 12),
  ),
];

Future<void> _fillReceiveExpiry(WidgetTester tester) async {
  final fields = find.widgetWithText(TextField, 'Expiry date');
  for (var i = 0; i < fields.evaluate().length; i++) {
    await tester.enterText(fields.at(i), '20 Jun 2027');
  }
  await tester.pump();
}

void main() {
  test('Invoice scan result keeps multiple extracted items', () {
    final result = InvoiceScanResult.fromJson({
      'supplierName': 'North Mill Supply',
      'invoiceNumber': 'INV-2048',
      'invoiceDate': '2026-12-18',
      'items': [
        {
          'name': 'Wheat Flour',
          'quantity': 4,
          'unit': 'sacks',
          'unitPrice': 68.5,
          'totalPrice': 274,
        },
        {
          'name': 'Palm Cooking Oil',
          'quantity': 2,
          'unit': 'tins',
          'unitPrice': 112,
          'totalPrice': 224,
        },
      ],
      'subtotal': 498,
      'tax': 0,
      'grandTotal': 498,
    });

    expect(result.items, hasLength(2));
    expect(result.items[1].name, 'Palm Cooking Oil');
    expect(result.grandTotal, 498);
  });

  test('Stock values accept RM prices, litres, and named dates', () {
    expect(parseStockNumber('RM 6.50 / litre'), 6.50);
    expect(parseStockNumber('RM 162.50'), 162.50);
    expect(parseStockNumber('10 litres'), 10);
    expect(parseStockDate('30 Dec 2026'), DateTime(2026, 12, 30));
    expect(formatUnitPrice(6.5, 'Litres'), 'RM 6.50 / litre');
    expect(formatRm(162.5), 'RM 162.50');
  });

  test('Ingredient matching ignores pack size and extra wording', () {
    const known = [
      'Wheat Flour',
      'Palm Cooking Oil',
      'Fine White Sugar',
      'Unsalted Butter',
    ];

    expect(
      matchKnownIngredient('High-Protein Wheat Flour (25kg Bag)', known),
      'Wheat Flour',
    );
    expect(
      matchKnownIngredient('Refined Palm Cooking Oil (17kg Tin)', known),
      'Palm Cooking Oil',
    );
    expect(
      matchKnownIngredient('Fine White Sugar (50kg Sack)', known),
      'Fine White Sugar',
    );
    expect(
      matchKnownIngredient('Instant Dry Yeast (500g Pack)', known),
      isNull,
    );
  });

  test('Pack size checks catch a 20kg invoice against 25kg stock', () {
    expect(extractPackSize('wheat flour (20kg)')?.label, '20kg');
    expect(extractPackSize('25kg sacks')?.label, '25kg');
    expect(
      packSizesDiffer(
        invoiceName: 'wheat flour (20kg)',
        invoiceUnit: 'kg',
        stockName: 'Wheat Flour',
        stockPackLabel: '25kg sacks',
        stockUnit: 'sacks',
      ),
      isTrue,
    );
    expect(
      packSizesDiffer(
        invoiceName: 'High-Protein Wheat Flour (25kg Bag)',
        invoiceUnit: 'bag',
        stockName: 'Wheat Flour',
        stockPackLabel: '25kg sacks',
        stockUnit: 'sacks',
      ),
      isFalse,
    );
  });

  testWidgets('Review screen shows editable invoice items and warnings', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InvoiceReviewPage(
          stockItems: _sampleStock,
          invoice: InvoiceScanResult(
            supplierName: 'North Mill Supply',
            items: [
              InvoiceItemDraft(
                name: 'High-Protein Wheat Flour (25kg Bag)',
                quantity: 4,
                unit: 'sacks',
                unitPrice: 68.5,
                totalPrice: 274,
              ),
              InvoiceItemDraft(
                name: 'Unknown Spice',
                quantity: 1,
                unit: 'kg',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Review Invoice'), findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Item 2'), findsOneWidget);
    expect(find.text('Missing or uncertain information'), findsOneWidget);
    expect(find.textContaining('Invoice number is missing.'), findsOneWidget);
    expect(
      find.textContaining('does not match a current inventory ingredient'),
      findsNothing,
    );
    expect(
      find.textContaining('will be added as a new product'),
      findsWidgets,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Invoice number'),
      'INV-2048',
    );
    await tester.pump();
    expect(find.textContaining('Invoice number is missing.'), findsNothing);

    await tester.tap(find.text('Add item'));
    await tester.pump();
    expect(find.text('Item 3'), findsOneWidget);
  });

  testWidgets('Manual invoice entry opens the review screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: InventoryPage(store: sampleInventoryStore())),
    );

    await tester.tap(find.text('Scan Supplier Invoice (OCR)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter manually'));
    await tester.pumpAndSettle();

    expect(find.text('Review Invoice'), findsOneWidget);
    expect(find.text('Supplier name'), findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Missing or uncertain information'), findsOneWidget);

    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();
    expect(find.text('Ingredient Inventory'), findsOneWidget);
    expect(
      find.text('Invoice reviewed. No stock changes were applied.'),
      findsOneWidget,
    );
    expect(find.text('4'), findsWidgets);
  });

  testWidgets('Similar invoice names match stock and unmatched items are new', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InvoiceReviewPage(
          stockItems: _sampleStock,
          invoice: InvoiceScanResult(
            supplierName: 'North Mill Supply',
            invoiceNumber: 'INV-9',
            invoiceDate: '2026-12-18',
            items: [
              InvoiceItemDraft(
                name: 'Fine White Sugar (50kg Sack)',
                quantity: 2,
                unit: 'sacks',
                unitPrice: 145,
                totalPrice: 290,
              ),
              InvoiceItemDraft(
                name: 'Instant Dry Yeast (500g Pack)',
                quantity: 3,
                unit: 'packs',
                unitPrice: 8.5,
                totalPrice: 25.5,
              ),
            ],
            subtotal: 315.5,
            tax: 0,
            grandTotal: 315.5,
          ),
        ),
      ),
    );

    expect(
      find.textContaining('Fine White Sugar (50kg Sack)" will be added'),
      findsNothing,
    );
    expect(
      find.textContaining(
        'Instant Dry Yeast (500g Pack)" will be added as a new product',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Finishing review receives matched stock and adds new products', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPage(
          store: sampleInventoryStore(),
          initialReview: InvoiceScanResult(
            invoiceNumber: 'INV-9',
            items: [
              InvoiceItemDraft(
                name: 'Fine White Sugar (50kg Sack)',
                quantity: 2,
                unit: 'sacks',
                unitPrice: 145,
                totalPrice: 290,
              ),
              InvoiceItemDraft(
                name: 'Instant Dry Yeast (500g Pack)',
                quantity: 3,
                unit: 'packs',
                unitPrice: 8.5,
                totalPrice: 25.5,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Review Invoice'), findsOneWidget);
    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();

    expect(find.text('Receive Stock'), findsOneWidget);
    expect(
      find.text(
        'New batch of Fine White Sugar: 2 sacks. Existing lots stay unchanged.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('This will be added as a new product with 3 packs'),
      findsOneWidget,
    );

    await _fillReceiveExpiry(tester);
    await tester.tap(find.text('Receive stock'));
    await tester.pumpAndSettle();

    expect(find.text('Ingredient Inventory'), findsOneWidget);
    expect(
      find.text(
        'Fine White Sugar received. Instant Dry Yeast (500g Pack) added as a new product.',
      ),
      findsOneWidget,
    );
    expect(find.text('5'), findsWidgets);
    expect(find.text('18 sacks'), findsWidgets);
    expect(find.text('2 sacks'), findsWidgets);
    expect(find.text('Instant Dry Yeast (500g Pack)'), findsWidgets);
    expect(find.textContaining('INV-9'), findsWidgets);
    expect(find.text('3 packs'), findsOneWidget);
  });

  testWidgets('A different pack size is added as a new product by default', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPage(
          store: sampleInventoryStore(),
          initialReview: InvoiceScanResult(
            invoiceNumber: 'INV-20KG',
            items: [
              InvoiceItemDraft(
                name: 'wheat flour (20kg)',
                quantity: 20,
                unit: 'kg',
                unitPrice: 3.2,
                totalPrice: 64,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();

    expect(find.text('Receive Stock'), findsOneWidget);
    expect(find.textContaining('The invoice pack is 20kg'), findsOneWidget);
    expect(
      find.textContaining('This will be added as a new product with 20 kg'),
      findsOneWidget,
    );

    await _fillReceiveExpiry(tester);
    await tester.tap(find.text('Receive stock'));
    await tester.pumpAndSettle();

    expect(find.text('42 sacks'), findsOneWidget);
    expect(find.text('wheat flour (20kg)'), findsWidgets);
    expect(find.textContaining('INV-20KG'), findsWidgets);
    expect(find.text('20 kg'), findsWidgets);
    expect(find.text('5'), findsWidgets);
  });

  testWidgets('The same invoice number cannot update stock twice', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPage(
          store: sampleInventoryStore(),
          initialReview: InvoiceScanResult(
            invoiceNumber: 'INV-9',
            items: [
              InvoiceItemDraft(
                name: 'Fine White Sugar (50kg Sack)',
                quantity: 2,
                unit: 'sacks',
                unitPrice: 145,
                totalPrice: 290,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();
    await _fillReceiveExpiry(tester);
    await tester.tap(find.text('Receive stock'));
    await tester.pumpAndSettle();
    expect(find.text('18 sacks'), findsWidgets);
    expect(find.text('2 sacks'), findsWidgets);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Scan Supplier Invoice (OCR)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter manually'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Invoice number'),
      'INV-9',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Ingredient name'),
      'Fine White Sugar (50kg Sack)',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Unit'), 'sacks');
    await tester.enterText(find.widgetWithText(TextField, 'Unit price'), '145');
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '290');
    await tester.ensureVisible(find.text('Finish review'));
    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This invoice was already received. Stock will not be updated again.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(
      find.text('This invoice was already received. Stock was not changed.'),
      findsOneWidget,
    );
    expect(find.text('18 sacks'), findsWidgets);
    expect(find.text('2 sacks'), findsWidgets);
    expect(find.text('4 sacks'), findsNothing);
  });

  testWidgets('The same batch and expiry add quantity to the existing lot', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPage(
          store: sampleInventoryStore(),
          initialReview: InvoiceScanResult(
            invoiceNumber: 'INV-SAME',
            items: [
              InvoiceItemDraft(
                name: 'Fine White Sugar (50kg Sack)',
                quantity: 2,
                unit: 'sacks',
                unitPrice: 145,
                totalPrice: 290,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish review'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Batch / Lot'), 'DRY-SGR-50');
    await tester.enterText(find.widgetWithText(TextField, 'Expiry date'), '10 Aug 2027');
    await tester.pump();
    expect(
      find.text('Fine White Sugar (50kg sacks) · DRY-SGR-50: 18 sacks → 20 sacks'),
      findsOneWidget,
    );

    await tester.tap(find.text('Receive stock'));
    await tester.pumpAndSettle();
    expect(find.text('20 sacks'), findsWidgets);
    expect(find.text('4'), findsWidgets);
  });

  testWidgets('OCR review accepts dairy stock values', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: InvoiceReviewPage(
          stockItems: _sampleStock,
          invoice: InvoiceScanResult(
            supplierName: 'ABC Dairy Supplier',
            invoiceNumber: 'INV-MILK',
            invoiceDate: '2026-12-18',
            items: [
              InvoiceItemDraft(
                name: 'Fresh Milk',
                quantity: 25,
                unit: 'Litres',
                unitPrice: 6.5,
                totalPrice: 162.5,
                minStock: 10,
                location: 'Chiller A',
                expiryDate: '30 Dec 2026',
                supplier: 'ABC Dairy Supplier',
              ),
            ],
            subtotal: 162.5,
            tax: 0,
            grandTotal: 162.5,
          ),
        ),
      ),
    );

    expect(find.text('Fresh Milk'), findsWidgets);
    expect(find.text('Litres'), findsWidgets);
    expect(find.text('ABC Dairy Supplier'), findsWidgets);
    expect(find.text('Minimum stock level'), findsNothing);
    expect(find.text('Storage location'), findsNothing);
    expect(find.text('Expiry date'), findsNothing);
    expect(find.textContaining('missing a minimum stock level'), findsNothing);
  });
}
