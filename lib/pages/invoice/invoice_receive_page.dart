import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/invoice_scan.dart';
import '../../models/stock_receive.dart';
import '../../utils/stock_value.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/inventory/inventory_header.dart';
import '../../widgets/invoice/invoice_receive_state.dart';
import '../../widgets/invoice/invoice_receive_widgets.dart';

class InvoiceReceivePage extends StatefulWidget {
  const InvoiceReceivePage({
    super.key,
    required this.invoice,
    required this.stockItems,
    this.alreadyReceived = false,
  });

  final InvoiceScanResult invoice;
  final List<StockMatchTarget> stockItems;
  final bool alreadyReceived;

  @override
  State<InvoiceReceivePage> createState() => _InvoiceReceivePageState();
}

class _InvoiceReceivePageState extends State<InvoiceReceivePage> {
  late final List<InvoiceReceiveLineState> _lines;

  @override
  void initState() {
    super.initState();
    final invoiceNumber = widget.invoice.invoiceNumber?.trim() ?? '';
    _lines = [
      for (final item in widget.invoice.items)
        if ((item.name ?? '').trim().isNotEmpty)
          InvoiceReceiveLineState.fromItem(
            item: item,
            stockItems: widget.stockItems,
            alreadyReceived: widget.alreadyReceived,
            invoiceNumber: invoiceNumber,
          ),
    ];
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      if (line.action == StockReceiveAction.skip) continue;
      if (line.batch.text.trim().isEmpty) {
        _showError('Item ${i + 1} needs a batch / lot.');
        return;
      }
      if (parseStockDate(line.expiry.text) == null) {
        _showError('Item ${i + 1} needs an expiry date.');
        return;
      }
    }

    Navigator.of(context).pop(
      StockReceiveResult(
        invoice: widget.invoice,
        lines: [
          for (final line in _lines)
            StockReceiveLine(
              item: line.item,
              action: line.action,
              matchedName: line.action == StockReceiveAction.receive
                  ? line.matchedName
                  : null,
              batchLot: line.batch.text.trim(),
              expiry: parseStockDate(line.expiry.text) ?? DateTime.now(),
            ),
        ],
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return EyeFlowScaffold(
      child: Column(
        children: [
          InventoryTitleBar(
            title: 'Receive Stock',
            safeArea: true,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: widget.alreadyReceived ? inventoryWarnBg : inventoryMint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    widget.alreadyReceived
                        ? 'This invoice was already received. Stock will not be updated again.'
                        : 'Confirm how each invoice line should update stock. A different batch or expiry is stored as a new stock row for the same product.',
                    style: TextStyle(
                      color: widget.alreadyReceived ? inventoryWarn : inventoryGreenDark,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < _lines.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  InvoiceReceiveLineCard(
                    index: i,
                    line: _lines[i],
                    stockItems: widget.stockItems,
                    locked: widget.alreadyReceived,
                    onChanged: () => setState(() {}),
                  ),
                ],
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
                  onPressed: _confirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: inventoryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    widget.alreadyReceived ? 'Done' : 'Receive stock',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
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
