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
