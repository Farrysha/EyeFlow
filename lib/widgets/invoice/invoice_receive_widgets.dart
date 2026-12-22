import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/stock_receive.dart';
import '../../utils/inventory_format.dart';
import '../../utils/stock_value.dart';
import 'invoice_receive_state.dart';

class InvoiceReceiveLineCard extends StatelessWidget {
  const InvoiceReceiveLineCard({
    super.key,
    required this.index,
    required this.line,
    required this.stockItems,
    required this.locked,
    required this.onChanged,
  });

  final int index;
  final InvoiceReceiveLineState line;
  final List<StockMatchTarget> stockItems;
  final bool locked;
  final VoidCallback onChanged;

  Future<void> _pickExpiry(BuildContext context) async {
    final current = parseStockDate(line.expiry.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    line.expiry.text = formatStockDate(picked);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final item = line.item;
    final match = line.matchIn(stockItems);
    final matchingLot = line.matchingLot(stockItems);
    final quantity = item.quantity;
    final unit = (item.unit ?? '').trim();
    final productNames = <String>[];
    for (final stock in stockItems) {
      if (!productNames.contains(stock.name)) productNames.add(stock.name);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: inventoryLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Item ${index + 1}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: inventoryInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.name ?? '',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: inventoryInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (quantity != null) '${formatInventoryQty(quantity)} $unit'.trim(),
              if (item.unitPrice != null) formatRm(item.unitPrice!),
            ].join(' · '),
            style: const TextStyle(color: inventoryMuted),
          ),
          if (quantity == null) ...[
            const SizedBox(height: 8),
            const Text(
              'Quantity is missing, so this line is skipped.',
              style: TextStyle(color: inventoryWarn, height: 1.3),
            ),
          ],
          if (line.packMismatch && match != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: inventoryWarnBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                invoicePackWarning(item, match),
                style: const TextStyle(color: inventoryInk, height: 1.35),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Receive'),
                selected: line.action == StockReceiveAction.receive,
                onSelected: locked || stockItems.isEmpty || quantity == null
                    ? null
                    : (_) {
                        line.action = StockReceiveAction.receive;
                        line.matchedName ??= productNames.first;
                        onChanged();
                      },
              ),
              ChoiceChip(
                label: const Text('Add as new'),
                selected: line.action == StockReceiveAction.addNew,
                onSelected: locked || quantity == null
                    ? null
                    : (_) {
                        line.action = StockReceiveAction.addNew;
                        onChanged();
                      },
              ),
              ChoiceChip(
                label: const Text('Skip'),
                selected: line.action == StockReceiveAction.skip,
                onSelected: locked
                    ? null
                    : (_) {
                        line.action = StockReceiveAction.skip;
                        onChanged();
                      },
              ),
            ],
          ),
          if (line.action == StockReceiveAction.receive) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('$index-${line.matchedName}'),
              initialValue: productNames.contains(line.matchedName)
                  ? line.matchedName
                  : productNames.first,
              decoration: InputDecoration(
                labelText: 'Receive into',
                filled: true,
                fillColor: inventoryPage,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: inventoryLine),
                ),
              ),
              items: [
                for (final name in productNames)
                  DropdownMenuItem(
                    value: name,
                    child: Text(name),
                  ),
              ],
              onChanged: locked
                  ? null
                  : (value) {
                      line.matchedName = value;
                      onChanged();
                    },
            ),
          ],
          if (line.action != StockReceiveAction.skip) ...[
            const SizedBox(height: 12),
            TextField(
              controller: line.batch,
              enabled: !locked,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                labelText: 'Batch / Lot',
                filled: true,
                fillColor: inventoryPage,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: line.expiry,
              enabled: !locked,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                labelText: 'Expiry date',
                hintText: '20 Jun 2027',
                filled: true,
                fillColor: inventoryPage,
                suffixIcon: IconButton(
                  tooltip: 'Pick expiry date',
                  onPressed: locked ? null : () => _pickExpiry(context),
                  icon: const Icon(Icons.calendar_today_outlined),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
          if (line.action == StockReceiveAction.receive &&
              match != null &&
              quantity != null) ...[
            const SizedBox(height: 10),
            Text(
              matchingLot != null
                  ? '${matchingLot.displayName}: ${formatInventoryQty(matchingLot.quantity)} ${matchingLot.unit} → ${formatInventoryQty(matchingLot.quantity + quantity)} ${matchingLot.unit}'
                  : 'New batch of ${match.name}: ${formatInventoryQty(quantity)} ${match.unit}. Existing lots stay unchanged.',
              style: const TextStyle(
                color: inventoryGreenDark,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (line.packMismatch)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'The invoice quantity will be added in the existing stock unit.',
                  style: TextStyle(color: inventoryWarn, height: 1.3),
                ),
              ),
          ],
          if (line.action == StockReceiveAction.addNew) ...[
            const SizedBox(height: 10),
            Text(
              'This will be added as a new product${quantity == null ? '' : ' with ${formatInventoryQty(quantity)} $unit'}.',
              style: const TextStyle(color: inventoryGreenDark, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}
