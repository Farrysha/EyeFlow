const _noiseWords = {
  'bag',
  'bags',
  'sack',
  'sacks',
  'tin',
  'tins',
  'pack',
  'packs',
  'block',
  'blocks',
  'bottle',
  'bottles',
  'box',
  'boxes',
  'carton',
  'cartons',
};

String normalizeIngredientName(String name) {
  var text = name.toLowerCase();
  text = text.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  text = text.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
  text = text.replaceAll(
    RegExp(r'\b\d+(\.\d+)?\s*(kg|g|mg|ml|l|lb|oz)?\b'),
    ' ',
  );
  return text
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty && !_noiseWords.contains(token))
      .join(' ');
}

bool ingredientNamesMatch(String left, String right) {
  final a = normalizeIngredientName(left);
  final b = normalizeIngredientName(right);
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  return a.contains(b) || b.contains(a);
}

String? matchKnownIngredient(String name, List<String> knownIngredients) {
  String? best;
  var bestLength = 0;
  for (final known in knownIngredients) {
    if (!ingredientNamesMatch(name, known)) continue;
    final length = normalizeIngredientName(known).length;
    if (length > bestLength) {
      best = known;
      bestLength = length;
    }
  }
  return best;
}
