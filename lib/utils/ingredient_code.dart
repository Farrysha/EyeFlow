final _ingredientCodePattern = RegExp(r'^ING-(\d+)$', caseSensitive: false);

String formatIngredientCode(int value) =>
    'ING-${value.toString().padLeft(4, '0')}';

int? parseIngredientCode(String value) {
  final match = _ingredientCodePattern.firstMatch(value.trim());
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

bool isIngredientCode(String value) => parseIngredientCode(value) != null;

String nextIngredientCode(Iterable<String> existing) {
  var max = 0;
  for (final value in existing) {
    final parsed = parseIngredientCode(value);
    if (parsed != null && parsed > max) max = parsed;
  }
  return formatIngredientCode(max + 1);
}

String ingredientDisplayId(String sku) {
  final value = sku.trim();
  return value.isEmpty ? '—' : value;
}
