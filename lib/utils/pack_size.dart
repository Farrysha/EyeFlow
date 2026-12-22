class PackSize {
  const PackSize(this.amount, this.unit);

  final double amount;
  final String unit;

  bool sameAs(PackSize other) {
    final left = _toBase(this);
    final right = _toBase(other);
    return left.unit == right.unit && (left.amount - right.amount).abs() < 0.001;
  }

  String get label {
    final amountText = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toString();
    return '$amountText$unit';
  }
}

PackSize? extractPackSize(String text) {
  final match = RegExp(
    r'(\d+(?:\.\d+)?)\s*(kg|g|mg|ml|l|litres?|liters?)\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return null;
  final amount = double.tryParse(match.group(1)!);
  if (amount == null) return null;
  return PackSize(amount, _normalizeMeasure(match.group(2)!));
}

String normalizeStockUnit(String unit) {
  final text = unit.trim().toLowerCase();
  if (text.isEmpty) return '';
  const aliases = {
    'sack': 'sack',
    'sacks': 'sack',
    'bag': 'sack',
    'bags': 'sack',
    'tin': 'tin',
    'tins': 'tin',
    'pack': 'pack',
    'packs': 'pack',
    'block': 'block',
    'blocks': 'block',
    'bottle': 'bottle',
    'bottles': 'bottle',
    'box': 'box',
    'boxes': 'box',
    'carton': 'carton',
    'cartons': 'carton',
    'pc': 'pcs',
    'pcs': 'pcs',
    'piece': 'pcs',
    'pieces': 'pcs',
    'kg': 'kg',
    'kgs': 'kg',
    'kilogram': 'kg',
    'kilograms': 'kg',
    'g': 'g',
    'gram': 'g',
    'grams': 'g',
    'mg': 'mg',
    'l': 'l',
    'litre': 'l',
    'litres': 'l',
    'liter': 'l',
    'liters': 'l',
    'ml': 'ml',
  };
  return aliases[text] ?? text;
}

bool isMeasureUnit(String unit) {
  const measures = {'kg', 'g', 'mg', 'l', 'ml'};
  return measures.contains(normalizeStockUnit(unit));
}

bool unitsConflict(String invoiceUnit, String stockUnit) {
  final invoice = normalizeStockUnit(invoiceUnit);
  final stock = normalizeStockUnit(stockUnit);
  if (invoice.isEmpty || stock.isEmpty) return false;
  if (invoice == stock) return false;
  if (isMeasureUnit(invoice) && isMeasureUnit(stock)) return true;
  if (isMeasureUnit(invoice) != isMeasureUnit(stock)) return true;
  return invoice != stock;
}

bool packSizesDiffer({
  required String invoiceName,
  required String invoiceUnit,
  required String stockName,
  required String stockPackLabel,
  required String stockUnit,
}) {
  final invoicePack = extractPackSize(invoiceName);
  final stockPack =
      extractPackSize(stockPackLabel) ?? extractPackSize(stockName);
  if (invoicePack != null && stockPack != null && !invoicePack.sameAs(stockPack)) {
    return true;
  }
  return unitsConflict(invoiceUnit, stockUnit);
}

String _normalizeMeasure(String unit) {
  final normalized = normalizeStockUnit(unit);
  return normalized.isEmpty ? unit.toLowerCase() : normalized;
}

PackSize _toBase(PackSize size) {
  switch (size.unit) {
    case 'g':
      return PackSize(size.amount / 1000, 'kg');
    case 'mg':
      return PackSize(size.amount / 1000000, 'kg');
    case 'ml':
      return PackSize(size.amount / 1000, 'l');
    default:
      return size;
  }
}
