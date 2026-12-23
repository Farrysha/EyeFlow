import '../models/inventory_stock.dart';
import 'inventory_stock_ops.dart';

enum InventorySort {
  nameAsc,
  nameDesc,
  quantityAsc,
  quantityDesc,
  expiryAsc,
  expiryDesc,
  recentlyAdded,
  recentlyUpdated,
}

enum InventoryStockFilter {
  all,
  inStock,
  lowStock,
  outOfStock,
  expiringSoon,
  expired,
}

enum InventoryStatus { inStock, lowStock, outOfStock, expiringSoon, expired }

const inventoryExpiringSoonDays = 30;

extension InventorySortLabel on InventorySort {
  String get label => switch (this) {
    InventorySort.nameAsc => 'Ingredient Name (A–Z)',
    InventorySort.nameDesc => 'Ingredient Name (Z–A)',
    InventorySort.quantityAsc => 'Quantity (Lowest to Highest)',
    InventorySort.quantityDesc => 'Quantity (Highest to Lowest)',
    InventorySort.expiryAsc => 'Expiry Date (Earliest First)',
    InventorySort.expiryDesc => 'Expiry Date (Latest First)',
    InventorySort.recentlyAdded => 'Recently Added',
    InventorySort.recentlyUpdated => 'Recently Updated',
  };
}

extension InventoryStockFilterLabel on InventoryStockFilter {
  String get label => switch (this) {
    InventoryStockFilter.all => 'All Ingredients',
    InventoryStockFilter.inStock => 'In Stock',
    InventoryStockFilter.lowStock => 'Low Stock',
    InventoryStockFilter.outOfStock => 'Out of Stock',
    InventoryStockFilter.expiringSoon => 'Expiring Soon',
    InventoryStockFilter.expired => 'Expired',
  };
}

extension InventoryStatusLabel on InventoryStatus {
  String get label => switch (this) {
    InventoryStatus.inStock => 'In Stock',
    InventoryStatus.lowStock => 'Low Stock',
    InventoryStatus.outOfStock => 'Out of Stock',
    InventoryStatus.expiringSoon => 'Expiring Soon',
    InventoryStatus.expired => 'Expired',
  };
}

DateTime inventoryDay(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isInventoryExpired(InventoryStockItem item, {DateTime? now}) {
  final today = inventoryDay(now ?? DateTime.now());
  return inventoryDay(item.expiry).isBefore(today);
}

bool isInventoryExpiringSoon(InventoryStockItem item, {DateTime? now}) {
  if (isInventoryExpired(item, now: now)) return false;
  final today = inventoryDay(now ?? DateTime.now());
  final limit = today.add(const Duration(days: inventoryExpiringSoonDays));
  return !inventoryDay(item.expiry).isAfter(limit);
}

InventoryStatus inventoryLotStatus(
  List<InventoryStockItem> items,
  InventoryStockItem item, {
  DateTime? now,
}) {
  if (isInventoryExpired(item, now: now)) return InventoryStatus.expired;
  if (item.quantity <= 0 || inventoryProductQuantity(items, item.name) <= 0) {
    return InventoryStatus.outOfStock;
  }
  if (isInventoryProductLowStock(items, item.name)) {
    return InventoryStatus.lowStock;
  }
  if (isInventoryExpiringSoon(item, now: now)) {
    return InventoryStatus.expiringSoon;
  }
  return InventoryStatus.inStock;
}

int inventoryInStockCount(List<InventoryStockItem> items) {
  final names = items.map((item) => item.name.toLowerCase()).toSet();
  return names.where((name) {
    final total = inventoryProductQuantity(items, name);
    return total > 0 && !isInventoryProductLowStock(items, name);
  }).length;
}

int inventoryOutOfStockCount(List<InventoryStockItem> items) {
  final names = items.map((item) => item.name.toLowerCase()).toSet();
  return names.where((name) => inventoryProductQuantity(items, name) <= 0).length;
}

List<String> inventoryCategories(List<InventoryStockItem> items) {
  final categories = items
      .map((item) => item.category.trim())
      .where((category) => category.isNotEmpty)
      .toSet()
      .toList()
    ..sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  return categories;
}

bool inventoryMatchesSearch(InventoryStockItem item, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  return item.name.toLowerCase().contains(needle) ||
      item.sku.toLowerCase().contains(needle) ||
      (item.ingredientId ?? '').toLowerCase().contains(needle);
}

bool inventoryMatchesFilter({
  required List<InventoryStockItem> items,
  required InventoryStockItem item,
  required InventoryStockFilter filter,
  required String category,
  DateTime? now,
}) {
  if (category.isNotEmpty &&
      item.category.toLowerCase() != category.toLowerCase()) {
    return false;
  }
  return switch (filter) {
    InventoryStockFilter.all => true,
    InventoryStockFilter.inStock =>
      inventoryLotStatus(items, item, now: now) == InventoryStatus.inStock,
    InventoryStockFilter.lowStock => isInventoryProductLowStock(items, item.name),
    InventoryStockFilter.outOfStock =>
      item.quantity <= 0 || inventoryProductQuantity(items, item.name) <= 0,
    InventoryStockFilter.expiringSoon => isInventoryExpiringSoon(item, now: now),
    InventoryStockFilter.expired => isInventoryExpired(item, now: now),
  };
}

List<InventoryStockItem> queryInventoryLots({
  required List<InventoryStockItem> items,
  required String search,
  required InventoryStockFilter filter,
  required String category,
  required InventorySort sort,
  DateTime? now,
}) {
  final visible = [
    for (final item in items)
      if (inventoryMatchesSearch(item, search) &&
          inventoryMatchesFilter(
            items: items,
            item: item,
            filter: filter,
            category: category,
            now: now,
          ))
        item,
  ];
  visible.sort((left, right) => _compareLots(left, right, sort));
  return visible;
}

int _compareLots(
  InventoryStockItem left,
  InventoryStockItem right,
  InventorySort sort,
) {
  final result = switch (sort) {
    InventorySort.nameAsc => left.name.toLowerCase().compareTo(
      right.name.toLowerCase(),
    ),
    InventorySort.nameDesc => right.name.toLowerCase().compareTo(
      left.name.toLowerCase(),
    ),
    InventorySort.quantityAsc => left.quantity.compareTo(right.quantity),
    InventorySort.quantityDesc => right.quantity.compareTo(left.quantity),
    InventorySort.expiryAsc => inventoryDay(left.expiry).compareTo(
      inventoryDay(right.expiry),
    ),
    InventorySort.expiryDesc => inventoryDay(right.expiry).compareTo(
      inventoryDay(left.expiry),
    ),
    InventorySort.recentlyAdded => right.receivedAt.compareTo(left.receivedAt),
    InventorySort.recentlyUpdated => right.updatedAt.compareTo(left.updatedAt),
  };
  if (result != 0) return result;
  final name = left.name.toLowerCase().compareTo(right.name.toLowerCase());
  if (name != 0) return name;
  final expiry = inventoryDay(left.expiry).compareTo(inventoryDay(right.expiry));
  if (expiry != 0) return expiry;
  return left.batchLot.toLowerCase().compareTo(right.batchLot.toLowerCase());
}
