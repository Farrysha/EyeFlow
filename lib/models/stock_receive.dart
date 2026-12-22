import 'invoice_scan.dart';

class StockMatchTarget {
  const StockMatchTarget({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.packLabel,
    required this.batchLot,
    required this.expiry,
  });

  final String name;
  final double quantity;
  final String unit;
  final String packLabel;
  final String batchLot;
  final DateTime expiry;

  String get displayName {
    final product = packLabel.isEmpty || packLabel == unit
        ? name
        : '$name ($packLabel)';
    if (batchLot.trim().isEmpty) return product;
    return '$product · $batchLot';
  }
}

enum StockReceiveAction { receive, addNew, skip }

class StockReceiveLine {
  const StockReceiveLine({
    required this.item,
    required this.action,
    required this.batchLot,
    required this.expiry,
    this.matchedName,
  });

  final InvoiceItemDraft item;
  final StockReceiveAction action;
  final String batchLot;
  final DateTime expiry;
  final String? matchedName;
}

class StockReceiveResult {
  const StockReceiveResult({
    required this.invoice,
    required this.lines,
  });

  final InvoiceScanResult invoice;
  final List<StockReceiveLine> lines;
}

bool sameStockDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}
