const _months = {
  'jan': 1,
  'january': 1,
  'feb': 2,
  'february': 2,
  'mar': 3,
  'march': 3,
  'apr': 4,
  'april': 4,
  'may': 5,
  'jun': 6,
  'june': 6,
  'jul': 7,
  'july': 7,
  'aug': 8,
  'august': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'oct': 10,
  'october': 10,
  'nov': 11,
  'november': 11,
  'dec': 12,
  'december': 12,
};

double? parseStockNumber(String? value) {
  if (value == null) return null;
  final text = value.trim();
  if (text.isEmpty) return null;
  final direct = double.tryParse(text.replaceAll(',', ''));
  if (direct != null) return direct;
  final match = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(text.replaceAll(',', ''));
  if (match == null) return null;
  return double.tryParse(match.group(0)!);
}

DateTime? parseStockDate(String? value) {
  if (value == null) return null;
  final text = value.trim();
  if (text.isEmpty) return null;

  final iso = DateTime.tryParse(text);
  if (iso != null) return DateTime(iso.year, iso.month, iso.day);

  final named = RegExp(
    r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$',
  ).firstMatch(text);
  if (named != null) {
    final day = int.parse(named.group(1)!);
    final month = _months[named.group(2)!.toLowerCase()];
    final year = int.parse(named.group(3)!);
    if (month != null) return DateTime(year, month, day);
  }

  final numeric = RegExp(
    r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$',
  ).firstMatch(text);
  if (numeric != null) {
    final day = int.parse(numeric.group(1)!);
    final month = int.parse(numeric.group(2)!);
    final year = int.parse(numeric.group(3)!);
    return DateTime(year, month, day);
  }
  return null;
}

String formatRm(double value) => 'RM ${value.toStringAsFixed(2)}';

String formatUnitPrice(double price, String unit) {
  final unitLabel = unit.trim().isEmpty ? 'unit' : _singularUnit(unit);
  return '${formatRm(price)} / $unitLabel';
}

String formatStockDate(DateTime date) {
  const labels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${labels[date.month - 1]} ${date.year}';
}

String _singularUnit(String unit) {
  final text = unit.trim().toLowerCase();
  if (text == 'litres' || text == 'liters' || text == 'litre' || text == 'liter') {
    return 'litre';
  }
  if (text.endsWith('s') && text.length > 3) {
    return text.substring(0, text.length - 1);
  }
  return unit.trim();
}
