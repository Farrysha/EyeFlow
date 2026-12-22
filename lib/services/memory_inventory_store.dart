import '../models/inventory_stock.dart';
import '../utils/product_image.dart';
import 'inventory_store.dart';

class MemoryInventoryStore implements InventoryStore {
  MemoryInventoryStore({
    List<InventoryStockItem>? items,
    Set<String>? receivedInvoiceNumbers,
  }) : _items = [...?items],
       _receivedInvoiceNumbers = {...?receivedInvoiceNumbers};

  final List<InventoryStockItem> _items;
  final Set<String> _receivedInvoiceNumbers;
  int _nextId = 1;

  @override
  Future<InventorySnapshot> load() async {
    return InventorySnapshot(
      items: [for (final item in _items) item],
      receivedInvoiceNumbers: {..._receivedInvoiceNumbers},
    );
  }

  @override
  Future<InventoryStockItem> saveLot(InventoryStockItem item) async {
    final saved = item.id == null
        ? item.copyWith(
            id: 'mem-${_nextId++}',
            ingredientId: item.ingredientId ?? 'ing-${item.name.toLowerCase()}',
            qtyReceived: item.qtyReceived ?? item.quantity,
          )
        : item;
    final index = _items.indexWhere((existing) => existing.id == saved.id);
    if (index == -1) {
      _items.add(saved);
    } else {
      _items[index] = saved;
    }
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
}
