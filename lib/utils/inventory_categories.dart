const inventoryDefaultCategories = [
  'Dry Ingredients',
  'Spices',
  'Dairy',
  'Oils & Fats',
  'Bakery',
  'Produce',
  'Packaging',
  'Beverages',
  'Others',
];

const inventoryDefaultCategory = 'Dry Ingredients';

List<String> mergeInventoryCategories(Iterable<String> extra) {
  final seen = <String>{};
  final categories = <String>[];
  for (final value in [...inventoryDefaultCategories, ...extra]) {
    final name = value.trim();
    if (name.isEmpty) continue;
    if (seen.add(name.toLowerCase())) categories.add(name);
  }
  categories.sort(
    (left, right) => left.toLowerCase().compareTo(right.toLowerCase()),
  );
  return categories;
}
