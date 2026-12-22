import '../models/inventory_stock.dart';

export 'memory_inventory_store.dart';
export 'supabase_inventory_store.dart';

abstract class InventoryStore {
  Future<InventorySnapshot> load();
  Future<InventoryStockItem> saveLot(InventoryStockItem item);
  Future<void> deleteLot(InventoryStockItem item);
  Future<void> markInvoiceReceived(String invoiceNumber);
  String? imageUrl(String? path);
  Future<InventoryStockItem> uploadProductImage({
    required InventoryStockItem item,
    required List<int> bytes,
    required String mimeType,
    required String fileName,
  });
  Future<InventoryStockItem> removeProductImage(InventoryStockItem item);
}
