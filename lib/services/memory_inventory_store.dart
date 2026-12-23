import '../models/inventory_stock.dart';
import '../utils/ingredient_code.dart';
import '../utils/product_image.dart';
import 'inventory_store.dart';

class MemoryInventoryStore implements InventoryStore {
  MemoryInventoryStore({
    List<InventoryStockItem>? items,
    Set<String>? receivedInvoiceNumbers,
  }) : _items = [...?items],
       _receivedInvoiceNumbers = {...?receivedInvoiceNumbers} {
    _assignMissingCodes();
  }

  final List<InventoryStockItem> _items;
  final Set<String> _receivedInvoiceNumbers;
  int _nextId = 1;

  @override
  Future<InventorySnapshot> load() async {
    _assignMissingCodes();
    return InventorySnapshot(
      items: [for (final item in _items) item],
      receivedInvoiceNumbers: {..._receivedInvoiceNumbers},
    );
  }

  @override
  Future<InventoryStockItem> saveLot(InventoryStockItem item) async {
    final existingProduct = _productFor(item);
    final sku = existingProduct?.sku.trim().isNotEmpty == true
        ? existingProduct!.sku
        : (isIngredientCode(item.sku) ? item.sku : nextIngredientCode(_skus));
    final saved = item.id == null
        ? item.copyWith(
            id: 'mem-${_nextId++}',
            ingredientId:
                item.ingredientId ??
                existingProduct?.ingredientId ??
                'ing-${item.name.toLowerCase()}',
            sku: sku,
            qtyReceived: item.qtyReceived ?? item.quantity,
            receivedAt: item.receivedAt,
          )
        : item.copyWith(
            ingredientId: item.ingredientId ?? existingProduct?.ingredientId,
            sku: sku,
          );
    final index = _items.indexWhere((existing) => existing.id == saved.id);
    if (index == -1) {
      _items.add(saved);
    } else {
      _items[index] = saved;
    }
    _syncProductSku(saved);
    return saved;
  }

  @override
  Future<void> deleteLot(InventoryStockItem item) async {
    _items.removeWhere((existing) => existing.id == item.id);
  }

  @override
  Future<void> markInvoiceReceived(String invoiceNumber) async {
    _receivedInvoiceNumbers.add(invoiceNumber);
  }

  @override
  String? imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    return path.startsWith('http') ? path : null;
  }

  @override
  Future<InventoryStockItem> uploadProductImage({
    required InventoryStockItem item,
    required List<int> bytes,
    required String mimeType,
    required String fileName,
  }) async {
    validateProductImage(bytes: bytes, mimeType: mimeType, fileName: fileName);
    final saved = item.copyWith(
      imagePath: 'memory/${item.ingredientId ?? item.name}',
    );
    await saveLot(saved);
    return saved;
  }

  @override
  Future<InventoryStockItem> removeProductImage(InventoryStockItem item) async {
    final saved = item.copyWith(clearImagePath: true);
    await saveLot(saved);
    return saved;
  }

  Iterable<String> get _skus => _items.map((item) => item.sku);

  InventoryStockItem? _productFor(InventoryStockItem item) {
    for (final existing in _items) {
      if (item.ingredientId != null &&
          existing.ingredientId == item.ingredientId) {
        return existing;
      }
      if (existing.name.toLowerCase() == item.name.toLowerCase()) {
        return existing;
      }
    }
    return null;
  }

  void _assignMissingCodes() {
    final assigned = <String, String>{};
    for (final item in _items) {
      final key = (item.ingredientId ?? item.name).toLowerCase();
      if (isIngredientCode(item.sku)) {
        assigned[key] = item.sku;
      }
    }
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      final key = (item.ingredientId ?? item.name).toLowerCase();
      final code = assigned[key] ?? nextIngredientCode({..._skus, ...assigned.values});
      assigned[key] = code;
      if (item.sku != code) {
        _items[i] = item.copyWith(sku: code);
      }
    }
  }

  void _syncProductSku(InventoryStockItem saved) {
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      final sameProduct = saved.ingredientId != null
          ? item.ingredientId == saved.ingredientId
          : item.name.toLowerCase() == saved.name.toLowerCase();
      if (sameProduct && item.sku != saved.sku) {
        _items[i] = item.copyWith(sku: saved.sku);
      }
    }
  }
}
