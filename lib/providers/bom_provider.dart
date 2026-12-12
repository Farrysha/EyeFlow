import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class BomProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;

  List<Product> products = [];
  List<Ingredient> ingredients = [];
  List<BomLine> lines = [];
  Product? selected;
  Map<String, double> calculated = {}; // ingredientId -> total qty
  String? error;
  String? info;
  bool loading = false;

  Ingredient? ingredientById(String? id) {
    for (final i in ingredients) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<void> init() async {
    loading = true;
    notifyListeners();
    try {
      final p = await _db.from('products').select().order('product_name');
      final i = await _db.from('ingredients').select().order('name');
      products = (p as List).map((e) => Product.fromMap(e)).toList();
      ingredients = (i as List).map((e) => Ingredient.fromMap(e)).toList();
    } catch (_) {
      error = 'Unable to load data. Please try again.';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> selectProduct(Product? p) async {
    selected = p;
    lines = [];
    calculated = {};
    error = info = null;
    notifyListeners();
    if (p == null) return;
    try {
      final rows = await _db.from('bom_recipe').select().eq('product_id', p.id);
      lines = (rows as List).map((e) => BomLine.fromMap(e)).toList();
    } catch (_) {
      error = 'Unable to load recipe. Please try again.';
    }
    notifyListeners();
  }

  void addLine() {
    lines.add(BomLine());
    notifyListeners();
  }

  void removeLine(int i) {
    lines.removeAt(i);
    notifyListeners();
  }

  void touch() => notifyListeners();

  /// Validation messages follow FR-05 exception flows.
  String? validate() {
    if (selected == null ||
        lines.isEmpty ||
        lines.any((l) => l.ingredientId == null)) {
      return 'Please complete all required recipe fields.';
    }
    if (lines.any((l) => ingredientById(l.ingredientId) == null)) {
      return 'Selected ingredient does not exist. Please select a valid ingredient.';
    }
    if (lines.any((l) => l.qtyPerUnit <= 0)) {
      return 'Invalid ingredient quantity. Please enter a value greater than zero.';
    }
    return null;
  }

  Future<bool> save() async {
    error = info = null;
    error = validate();
    if (error != null) {
      notifyListeners();
      return false;
    }
    try {
      await _db.from('bom_recipe').delete().eq('product_id', selected!.id);
      await _db.from('bom_recipe').insert([
        for (final l in lines)
          {
            'product_id': selected!.id,
            'ingredient_id': l.ingredientId,
            'stage_name': l.stage,
            'qty_required_per_unit': l.qtyPerUnit,
          },
      ]);
      info = 'Recipe saved.';
      notifyListeners();
      return true;
    } catch (_) {
      error = 'Unable to save recipe. Please try again.';
      notifyListeners();
      return false;
    }
  }

  /// FR-05 AC-02 / UC-08: required raw material = qty per unit x production qty.
  void calculate(double productionQty) {
    error = info = null;
    calculated = {};
    if (productionQty <= 0) {
      error = 'Invalid production quantity. Please enter a value greater than zero.';
    } else if (validate() != null) {
      error = validate();
    } else {
      for (final l in lines) {
        calculated.update(
          l.ingredientId!,
          (v) => v + l.qtyPerUnit * productionQty,
          ifAbsent: () => l.qtyPerUnit * productionQty,
        );
      }
    }
    notifyListeners();
  }
}
