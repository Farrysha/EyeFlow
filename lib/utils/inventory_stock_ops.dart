import '../models/inventory_stock.dart';
import '../models/stock_receive.dart';

int inventoryProductCount(List<InventoryStockItem> items) =>
    items.map((item) => item.name.toLowerCase()).toSet().length;

double inventoryProductQuantity(List<InventoryStockItem> items, String name) {
  final key = name.toLowerCase();
  return items
      .where((item) => item.name.toLowerCase() == key)
      .fold<double>(0, (sum, item) => sum + item.quantity);
}

bool isInventoryProductLowStock(List<InventoryStockItem> items, String name) {
  final key = name.toLowerCase();
  final lots = items.where((item) => item.name.toLowerCase() == key);
  if (lots.isEmpty) return false;
  final sample = lots.first;
  final total = inventoryProductQuantity(items, name);
  if (sample.parLevel <= 0 || total >= sample.parLevel * 0.9) return false;
  return true;
}

int inventoryLowStockCount(List<InventoryStockItem> items) {
  final names = items.map((item) => item.name.toLowerCase()).toSet();
  return names.where((name) => isInventoryProductLowStock(items, name)).length;
}

int inventoryLotIndex(
  List<InventoryStockItem> items, {
  required String name,
  required String batchLot,
  required DateTime expiry,
}) {
  return items.indexWhere(
    (item) =>
        item.name.toLowerCase() == name.toLowerCase() &&
        item.batchLot == batchLot &&
        sameStockDay(item.expiry, expiry),
  );
}

List<InventoryStockItem> sortedInventoryLots(List<InventoryStockItem> items) {
  final productOrder = <String, int>{};
  for (final item in items) {
    productOrder.putIfAbsent(item.name.toLowerCase(), () => productOrder.length);
  }
  final sorted = [...items];
  sorted.sort((left, right) {
    final product = productOrder[left.name.toLowerCase()]!.compareTo(
      productOrder[right.name.toLowerCase()]!,
    );
    if (product != 0) return product;
    final expiry = DateTime(
      left.expiry.year,
      left.expiry.month,
      left.expiry.day,
    ).compareTo(
      DateTime(right.expiry.year, right.expiry.month, right.expiry.day),
    );
    if (expiry != 0) return expiry;
    return left.batchLot.toLowerCase().compareTo(right.batchLot.toLowerCase());
  });
  return sorted;
}

class InvoiceReceivePlan {
  const InvoiceReceivePlan({
    required this.pending,
    required this.received,
    required this.added,
  });

  final List<InventoryStockItem> pending;
  final List<String> received;
  final List<String> added;
}

InvoiceReceivePlan planInvoiceReceive({
  required List<InventoryStockItem> items,
  required StockReceiveResult result,
}) {
  final invoiceNumber = result.invoice.invoiceNumber?.trim() ?? '';
  final received = <String>[];
  final added = <String>[];
  final pending = <InventoryStockItem>[];

  for (final line in result.lines) {
    final item = line.item;
    final name = item.name?.trim() ?? '';
    if (name.isEmpty || line.action == StockReceiveAction.skip) continue;

    final batchLot = line.batchLot.trim().isEmpty
        ? (invoiceNumber.isNotEmpty ? invoiceNumber : 'INV-NEW')
        : line.batchLot.trim();
    final expiry = line.expiry;

    if (line.action == StockReceiveAction.receive) {
      final matchedName = line.matchedName?.trim() ?? '';
      final productIndex = items.indexWhere((stock) => stock.name == matchedName);
      if (productIndex != -1) {
        final lotIndex = inventoryLotIndex(
          items,
          name: matchedName,
          batchLot: batchLot,
          expiry: expiry,
        );
        if (lotIndex != -1) {
          final current = items[lotIndex];
          pending.add(
            current.copyWith(
              quantity: current.quantity + (item.quantity ?? 0),
              unitPrice: item.unitPrice ?? current.unitPrice,
              updatedAt: DateTime.now(),
              supplier: (result.invoice.supplierName ?? '').trim().isEmpty
                  ? current.supplier
                  : result.invoice.supplierName!.trim(),
              qtyReceived:
                  (current.qtyReceived ?? current.quantity) +
                  (item.quantity ?? 0),
            ),
          );
        } else {
          final template = items[productIndex];
          pending.add(
            template.copyWith(
              clearId: true,
              quantity: item.quantity ?? 0,
              unitPrice: item.unitPrice ?? template.unitPrice,
              updatedAt: DateTime.now(),
              batchLot: batchLot,
              expiry: expiry,
              sku: batchLot,
              qtyReceived: item.quantity ?? 0,
              supplier: (result.invoice.supplierName ?? '').trim().isEmpty
                  ? template.supplier
                  : result.invoice.supplierName!.trim(),
            ),
          );
        }
        received.add(matchedName);
        continue;
      }
    }

    final unit = (item.unit ?? '').trim().isEmpty ? 'pcs' : item.unit!.trim();
    pending.add(
      InventoryStockItem(
        name: name,
        packLabel: unit,
        sku: batchLot,
        category: 'Dry Ingredients',
        quantity: item.quantity ?? 0,
        unit: unit,
        parLevel: 20,
        unitPrice: item.unitPrice ?? 0,
        updatedAt: DateTime.now(),
        batchLot: batchLot,
        expiry: expiry,
        location: 'Unassigned',
        supplier: (result.invoice.supplierName ?? '').trim(),
        qtyReceived: item.quantity ?? 0,
      ),
    );
    added.add(name);
  }

  return InvoiceReceivePlan(pending: pending, received: received, added: added);
}

String invoiceReceiveMessage(List<String> received, List<String> added) {
  if (received.isEmpty && added.isEmpty) {
    return 'Invoice reviewed. No stock changes were applied.';
  }
  final parts = <String>[];
  if (received.length == 1) {
    parts.add('${received.first} received');
  } else if (received.length > 1) {
    parts.add('${received.length} items received');
  }
  if (added.length == 1) {
    parts.add('${added.first} added as a new product');
  } else if (added.length > 1) {
    parts.add('${added.length} new products added');
  }
  return '${parts.join('. ')}.';
}

List<StockMatchTarget> stockMatchTargets(List<InventoryStockItem> items) {
  return [
    for (final item in items)
      StockMatchTarget(
        name: item.name,
        quantity: item.quantity,
        unit: item.unit,
        packLabel: item.packLabel,
        batchLot: item.batchLot,
        expiry: item.expiry,
      ),
  ];
}
