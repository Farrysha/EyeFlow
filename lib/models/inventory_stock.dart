class InventoryStockItem {
  const InventoryStockItem({
    this.id,
    this.ingredientId,
    required this.name,
    required this.packLabel,
    required this.sku,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.parLevel,
    required this.unitPrice,
    required this.updatedAt,
    required this.batchLot,
    required this.expiry,
    required this.location,
    this.supplier = '',
    this.qtyReceived,
    this.imagePath,
    DateTime? receivedAt,
  }) : receivedAt = receivedAt ?? updatedAt;

  final String? id;
  final String? ingredientId;
  final String name;
  final String packLabel;
  final String sku;
  final String category;
  final double quantity;
  final String unit;
  final double parLevel;
  final double unitPrice;
  final DateTime updatedAt;
  final String batchLot;
  final DateTime expiry;
  final String location;
  final String supplier;
  final double? qtyReceived;
  final String? imagePath;
  final DateTime receivedAt;

  double get totalStockValue => quantity * unitPrice;

  InventoryStockItem copyWith({
    String? id,
    String? ingredientId,
    bool clearId = false,
    String? name,
    String? packLabel,
    String? sku,
    String? category,
    double? quantity,
    String? unit,
    double? parLevel,
    double? unitPrice,
    DateTime? updatedAt,
    String? batchLot,
    DateTime? expiry,
    String? location,
    String? supplier,
    double? qtyReceived,
    String? imagePath,
    bool clearImagePath = false,
    DateTime? receivedAt,
  }) {
    return InventoryStockItem(
      id: clearId ? null : (id ?? this.id),
      ingredientId: ingredientId ?? this.ingredientId,
      name: name ?? this.name,
      packLabel: packLabel ?? this.packLabel,
      sku: sku ?? this.sku,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      parLevel: parLevel ?? this.parLevel,
      unitPrice: unitPrice ?? this.unitPrice,
      updatedAt: updatedAt ?? this.updatedAt,
      batchLot: batchLot ?? this.batchLot,
      expiry: expiry ?? this.expiry,
      location: location ?? this.location,
      supplier: supplier ?? this.supplier,
      qtyReceived: qtyReceived ?? this.qtyReceived,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      receivedAt: receivedAt ?? this.receivedAt,
    );
  }
}

class InventorySnapshot {
  const InventorySnapshot({
    required this.items,
    required this.receivedInvoiceNumbers,
  });

  final List<InventoryStockItem> items;
  final Set<String> receivedInvoiceNumbers;
}
