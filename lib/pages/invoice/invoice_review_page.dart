import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/invoice_scan.dart';
import '../../models/stock_receive.dart';
import '../../utils/ingredient_match.dart';
import '../../utils/inventory_format.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/inventory/inventory_header.dart';
import '../../widgets/invoice/invoice_review_editors.dart';
import '../../widgets/invoice/invoice_review_widgets.dart';
import '../invoice_receive.dart';

class InvoiceReviewPage extends StatefulWidget {
  const InvoiceReviewPage({
    super.key,
    required this.invoice,
    required this.stockItems,
    this.receivedInvoiceNumbers = const {},
    this.fromScan = true,
  });

  final InvoiceScanResult invoice;
  final List<StockMatchTarget> stockItems;
  final Set<String> receivedInvoiceNumbers;
  final bool fromScan;

  List<String> get knownIngredients =>
      stockItems.map((item) => item.name).toList();

  @override
  State<InvoiceReviewPage> createState() => _InvoiceReviewPageState();
}

class _InvoiceReviewPageState extends State<InvoiceReviewPage> {
  late final TextEditingController _supplier;
  late final TextEditingController _invoiceNumber;
  late final TextEditingController _invoiceDate;
  late final TextEditingController _subtotal;
  late final TextEditingController _tax;
  late final TextEditingController _grandTotal;
  late final List<InvoiceReviewEditors> _items;

  @override
  void initState() {
    super.initState();
    final invoice = widget.invoice;
    _supplier = TextEditingController(text: invoice.supplierName ?? '');
    _invoiceNumber = TextEditingController(text: invoice.invoiceNumber ?? '');
    _invoiceDate = TextEditingController(text: invoice.invoiceDate ?? '');
    _subtotal = TextEditingController(text: formatInvoiceNumber(invoice.subtotal));
    _tax = TextEditingController(text: formatInvoiceNumber(invoice.tax));
    _grandTotal = TextEditingController(text: formatInvoiceNumber(invoice.grandTotal));
    final sourceItems = invoice.items.isEmpty
        ? [InvoiceItemDraft.blank()]
        : invoice.items;
    _items = sourceItems.map(InvoiceReviewEditors.fromDraft).toList();
    for (final controller in _headerControllers) {
      controller.addListener(_refresh);
    }
    for (final item in _items) {
      item.addListener(_refresh);
    }
  }

  List<TextEditingController> get _headerControllers => [
        _supplier,
        _invoiceNumber,
        _invoiceDate,
        _subtotal,
        _tax,
        _grandTotal,
      ];

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in _headerControllers) {
      controller.dispose();
    }
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  List<String> get _warnings {
    final warnings = <String>[];
    if (_supplier.text.trim().isEmpty) {
      warnings.add('Supplier name is missing.');
    }
    if (_invoiceNumber.text.trim().isEmpty) {
      warnings.add('Invoice number is missing.');
    }
    if (_invoiceDate.text.trim().isEmpty) {
      warnings.add('Invoice date is missing.');
    }
    if (_items.every((item) => item.isBlank)) {
      warnings.add('No invoice items were extracted.');
    }
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.isBlank) continue;
      final label = 'Item ${i + 1}';
      if (item.name.text.trim().isEmpty) {
        warnings.add('$label is missing an ingredient name.');
      }
      if (parseInvoiceNumber(item.quantity.text) == null) {
        warnings.add('$label is missing a quantity.');
      }
      if (item.unit.text.trim().isEmpty) {
        warnings.add('$label is missing a unit.');
      }
      if (parseInvoiceNumber(item.unitPrice.text) == null) {
        warnings.add('$label is missing a unit price.');
      }
      if (parseInvoiceNumber(item.totalPrice.text) == null &&
          invoiceLineTotal(item) == null) {
        warnings.add('$label is missing a total price.');
      }
      final quantity = parseInvoiceNumber(item.quantity.text);
      final unitPrice = parseInvoiceNumber(item.unitPrice.text);
      final totalPrice = parseInvoiceNumber(item.totalPrice.text);
      if (quantity != null && unitPrice != null && totalPrice != null) {
        final expected = quantity * unitPrice;
        if ((expected - totalPrice).abs() > 0.05) {
          warnings.add(
            '$label total price does not match quantity × unit price.',
          );
        }
      }
    }
    if (parseInvoiceNumber(_subtotal.text) == null) {
      warnings.add('Subtotal is missing.');
    }
    if (parseInvoiceNumber(_tax.text) == null) {
      warnings.add('Tax is missing.');
    }
    if (parseInvoiceNumber(_grandTotal.text) == null) {
      warnings.add('Grand total is missing.');
    }
    return warnings;
  }

  bool _isNewProduct(String name) {
    return matchKnownIngredient(name, widget.knownIngredients) == null;
  }

  List<String> get _newProductNotes {
    final notes = <String>[];
    for (var i = 0; i < _items.length; i++) {
      final name = _items[i].name.text.trim();
      if (name.isEmpty || !_isNewProduct(name)) continue;
      notes.add(
        'Item ${i + 1} "$name" will be added as a new product unless you match it on the next screen.',
      );
    }
    return notes;
  }

  InvoiceScanResult _reviewedInvoice() {
    return InvoiceScanResult(
      supplierName: _supplier.text.trim(),
      invoiceNumber: _invoiceNumber.text.trim(),
      invoiceDate: _invoiceDate.text.trim(),
      items: [
        for (final item in _items)
          if (!item.isBlank)
            InvoiceItemDraft(
              name: item.name.text.trim(),
              quantity: parseInvoiceNumber(item.quantity.text),
              unit: item.unit.text.trim(),
              unitPrice: parseInvoiceNumber(item.unitPrice.text),
              totalPrice: parseInvoiceNumber(item.totalPrice.text) ??
                  invoiceLineTotal(item),
              supplier: _supplier.text.trim(),
            ),
      ],
      subtotal: parseInvoiceNumber(_subtotal.text),
      tax: parseInvoiceNumber(_tax.text),
      grandTotal: parseInvoiceNumber(_grandTotal.text),
    );
  }

  void _addItem() {
    final item = InvoiceReviewEditors.fromDraft(InvoiceItemDraft.blank());
    item.addListener(_refresh);
    setState(() => _items.add(item));
  }

  void _removeItem(int index) {
    if (_items.length == 1) {
      _items.first.clear();
      setState(() {});
      return;
    }
    final item = _items.removeAt(index);
    item.dispose();
    setState(() {});
  }

  Future<void> _finishReview() async {
    final reviewed = _reviewedInvoice();
    if (reviewed.items.isEmpty) {
      Navigator.of(context).pop(
        StockReceiveResult(invoice: reviewed, lines: const []),
      );
      return;
    }

    final invoiceNumber = reviewed.invoiceNumber?.trim() ?? '';
    final result = await Navigator.of(context).push<StockReceiveResult>(
      MaterialPageRoute(
        builder: (_) => InvoiceReceivePage(
          invoice: reviewed,
          stockItems: widget.stockItems,
          alreadyReceived: invoiceNumber.isNotEmpty &&
              widget.receivedInvoiceNumbers.contains(invoiceNumber),
        ),
      ),
    );
    if (!mounted || result == null) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final warnings = _warnings;
    final newProductNotes = _newProductNotes;
    return EyeFlowScaffold(
      child: Column(
        children: [
          InventoryTitleBar(
            title: 'Review Invoice',
            safeArea: true,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                InvoiceNoticeCard(
                  background: inventoryMint,
                  child: Text(
                    widget.fromScan
                        ? 'Check the extracted details and correct anything that looks wrong. Next you will confirm how each item updates stock.'
                        : 'Enter the invoice details manually. Next you will confirm how each item updates stock.',
                    style: const TextStyle(
                      color: inventoryGreenDark,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (newProductNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  InvoiceNoticeCard(
                    background: inventoryMint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'New products',
                          style: TextStyle(
                            color: inventoryGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final note in newProductNotes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• $note',
                              style: const TextStyle(
                                color: inventoryInk,
                                height: 1.3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (warnings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  InvoiceNoticeCard(
                    background: inventoryWarnBg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Missing or uncertain information',
                          style: TextStyle(
                            color: inventoryWarn,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final warning in warnings)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• $warning',
                              style: const TextStyle(
                                color: inventoryInk,
                                height: 1.3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                InvoiceSectionCard(
                  title: 'Supplier details',
                  child: Column(
                    children: [
                      InvoiceReviewField(
                        controller: _supplier,
                        label: 'Supplier name',
                        missing: _supplier.text.trim().isEmpty,
                      ),
                      const SizedBox(height: 12),
                      InvoiceReviewField(
                        controller: _invoiceNumber,
                        label: 'Invoice number',
                        missing: _invoiceNumber.text.trim().isEmpty,
                      ),
                      const SizedBox(height: 12),
                      InvoiceReviewField(
                        controller: _invoiceDate,
                        label: 'Invoice date',
                        hint: '22 Dec 2026',
                        missing: _invoiceDate.text.trim().isEmpty,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                InvoiceSectionCard(
                  title: 'Invoice items',
                  trailing: TextButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add item'),
                    style: TextButton.styleFrom(foregroundColor: inventoryGreenDark),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < _items.length; i++) ...[
                        if (i > 0) const SizedBox(height: 12),
                        InvoiceReviewItemCard(
                          index: i,
                          item: _items[i],
                          newProduct: _items[i].name.text.trim().isNotEmpty &&
                              _isNewProduct(_items[i].name.text),
                          onRemove: () => _removeItem(i),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                InvoiceSectionCard(
                  title: 'Totals',
                  child: Column(
                    children: [
                      InvoiceReviewField(
                        controller: _subtotal,
                        label: 'Subtotal',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        missing: parseInvoiceNumber(_subtotal.text) == null,
                      ),
                      const SizedBox(height: 12),
                      InvoiceReviewField(
                        controller: _tax,
                        label: 'Tax',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        missing: parseInvoiceNumber(_tax.text) == null,
                      ),
                      const SizedBox(height: 12),
                      InvoiceReviewField(
                        controller: _grandTotal,
                        label: 'Grand total',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        missing: parseInvoiceNumber(_grandTotal.text) == null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _finishReview,
                  style: FilledButton.styleFrom(
                    backgroundColor: inventoryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Finish review',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
