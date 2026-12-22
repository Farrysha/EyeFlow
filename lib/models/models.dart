enum UserRole {
  productionSupervisor,
  verificationStaff,
  inventoryStaff,
  management,
}

UserRole roleFromDb(String s) => switch (s) {
  'verification_staff' => UserRole.verificationStaff,
  'inventory_staff' => UserRole.inventoryStaff,
  'management' => UserRole.management,
  _ => UserRole.productionSupervisor,
};

String roleLabel(UserRole r) => switch (r) {
  UserRole.productionSupervisor => 'Production Supervisor',
  UserRole.verificationStaff => 'Verification Staff',
  UserRole.inventoryStaff => 'Inventory Staff',
  UserRole.management => 'Management',
};

class AppUser {
  final String id, fullName, email;
  final UserRole role;
  AppUser(this.id, this.fullName, this.email, this.role);
  factory AppUser.fromMap(Map<String, dynamic> m) =>
      AppUser(m['user_id'], m['full_name'], m['email'], roleFromDb(m['role']));
}

class Ingredient {
  final String id, name, unit;
  Ingredient(this.id, this.name, this.unit);
  factory Ingredient.fromMap(Map<String, dynamic> m) =>
      Ingredient(m['ingredient_id'], m['name'], m['unit_of_measure']);
}

class Product {
  final String id, name;
  Product(this.id, this.name);
  factory Product.fromMap(Map<String, dynamic> m) =>
      Product(m['product_id'], m['product_name']);
}

class BomLine {
  String? ingredientId;
  String stage;
  double qtyPerUnit;
  BomLine({this.ingredientId, this.stage = 'Prep', this.qtyPerUnit = 0});
  factory BomLine.fromMap(Map<String, dynamic> m) => BomLine(
    ingredientId: m['ingredient_id'],
    stage: m['stage_name'],
    qtyPerUnit: (m['qty_required_per_unit'] as num).toDouble(),
  );
}

// ───────────────────────── FR-03 Production Verification ─────────────────────

/// Status of a production record (SRS Table 3.18: Pending / Verified / Rejected).
enum ProductionStatus { pending, verified, rejected }

ProductionStatus statusFromDb(String? s) => switch (s) {
  'Verified' => ProductionStatus.verified,
  'Rejected' => ProductionStatus.rejected,
  _ => ProductionStatus.pending,
};

String statusToDb(ProductionStatus s) => switch (s) {
  ProductionStatus.pending => 'Pending',
  ProductionStatus.verified => 'Verified',
  ProductionStatus.rejected => 'Rejected',
};

String statusLabel(ProductionStatus s) => switch (s) {
  ProductionStatus.pending => 'Pending',
  ProductionStatus.verified => 'Verified',
  ProductionStatus.rejected => 'Rejected',
};

/// One ingredient batch consumed by a production entry, as shown to the verifier.
class ConsumptionLine {
  final String ingredientName;
  final String unit;
  final String lotNumber;
  final DateTime? expiryDate;
  final String? storageLocation;
  final double qtyConsumed;
  final double qtyWasted;

  ConsumptionLine({
    required this.ingredientName,
    required this.unit,
    required this.lotNumber,
    required this.qtyConsumed,
    required this.qtyWasted,
    this.expiryDate,
    this.storageLocation,
  });

  /// Expects the row shape selected in VerificationProvider.
  factory ConsumptionLine.fromMap(Map<String, dynamic> m) {
    final batch = (m['ingredient_batch'] as Map?)?.cast<String, dynamic>();
    final ingredient = (batch?['ingredients'] as Map?)?.cast<String, dynamic>();
    return ConsumptionLine(
      ingredientName: (ingredient?['name'] as String?) ?? 'Unknown ingredient',
      unit: (ingredient?['unit_of_measure'] as String?) ?? '',
      lotNumber: (batch?['lot_number'] as String?) ?? '-',
      expiryDate: _parseDate(batch?['expiry_date']),
      storageLocation: batch?['storage_location'] as String?,
      qtyConsumed: _toDouble(m['qty_consumed']),
      qtyWasted: _toDouble(m['qty_wasted']),
    );
  }
}

/// A production record in the verification queue (FR-02 writes it, FR-03 actions it).
class ProductionLog {
  final String id;
  final String batchCode;
  final String productName;
  final String stageName;
  final double qtyProduced;
  final double qtyWasted;
  final String? wastageReason;
  final ProductionStatus status;
  final String loggedByName;
  final DateTime? loggedAt;
  final String? verifiedByName;
  final DateTime? verifiedAt;
  final String? rejectionReason;
  final List<ConsumptionLine> consumption;

  ProductionLog({
    required this.id,
    required this.batchCode,
    required this.productName,
    required this.stageName,
    required this.qtyProduced,
    required this.qtyWasted,
    required this.status,
    required this.loggedByName,
    required this.consumption,
    this.wastageReason,
    this.loggedAt,
    this.verifiedByName,
    this.verifiedAt,
    this.rejectionReason,
  });

  factory ProductionLog.fromMap(Map<String, dynamic> m) {
    final product = (m['products'] as Map?)?.cast<String, dynamic>();
    final loggedBy = (m['logged_by_user'] as Map?)?.cast<String, dynamic>();
    final verifiedBy = (m['verified_by_user'] as Map?)?.cast<String, dynamic>();
    final lines = (m['production_consumption'] as List? ?? const [])
        .map((e) => ConsumptionLine.fromMap((e as Map).cast<String, dynamic>()))
        .toList();
    return ProductionLog(
      id: m['prod_log_id'] as String,
      batchCode: (m['batch_code'] as String?) ?? '-',
      productName: (product?['product_name'] as String?) ?? 'Unknown product',
      stageName: (m['stage_name'] as String?) ?? '-',
      qtyProduced: _toDouble(m['qty_produced']),
      qtyWasted: _toDouble(m['qty_wasted']),
      wastageReason: m['wastage_reason'] as String?,
      status: statusFromDb(m['status'] as String?),
      loggedByName: (loggedBy?['full_name'] as String?) ?? 'Unknown user',
      loggedAt: _parseDate(m['logged_at']),
      verifiedByName: verifiedBy?['full_name'] as String?,
      verifiedAt: _parseDate(m['verified_at']),
      rejectionReason: m['rejection_reason'] as String?,
      consumption: lines,
    );
  }

  double get totalConsumed =>
      consumption.fold(0, (sum, l) => sum + l.qtyConsumed);
}

double _toDouble(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

DateTime? _parseDate(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;
