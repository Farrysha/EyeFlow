import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventory_stock.dart';
import '../utils/ingredient_code.dart';
import '../utils/product_image.dart';
import 'inventory_store.dart';

class SupabaseInventoryStore implements InventoryStore {
  SupabaseInventoryStore({SupabaseClient? client})
    : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  @override
  Future<InventorySnapshot> load() async {
    final rows = await _db
        .from('ingredient_batch')
        .select(
          'ing_batch_id, ingredient_id, supplier_name, lot_number, qty_received, qty_remaining, unit_cost, expiry_date, storage_location, received_date, updated_at, ingredients(name, unit_of_measure, current_unit_cost, pack_label, sku, category, par_level, image_path, updated_at)',
        )
        .order('received_date');
    final invoices = await _db
        .from('received_invoice_numbers')
        .select('invoice_number');

    final items = [
      for (final row in rows as List)
        _itemFromRow(Map<String, dynamic>.from(row as Map)),
    ];
    return InventorySnapshot(
      items: await _ensureIngredientCodes(items),
      receivedInvoiceNumbers: {
        for (final row in invoices as List)
          (row as Map)['invoice_number'] as String,
      },
    );
  }

  @override
  Future<InventoryStockItem> saveLot(InventoryStockItem item) async {
    final ingredientId = await _upsertIngredient(item);
    final expiry = _dateOnly(item.expiry);
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {
      'ingredient_id': ingredientId,
      'supplier_name': item.supplier.trim().isEmpty ? null : item.supplier.trim(),
      'lot_number': item.batchLot,
      'qty_remaining': item.quantity,
      'unit_cost': item.unitPrice,
      'expiry_date': expiry,
      'storage_location': item.location,
      'updated_at': now,
    };

    Map<String, dynamic> saved;
    if (item.id != null) {
      saved = Map<String, dynamic>.from(
        await _db
            .from('ingredient_batch')
            .update({
              ...payload,
              'qty_received': _qtyReceived(item),
            })
            .eq('ing_batch_id', item.id!)
            .select()
            .single(),
      );
    } else {
      final existing = await _db
          .from('ingredient_batch')
          .select()
          .eq('ingredient_id', ingredientId)
          .eq('lot_number', item.batchLot)
          .eq('expiry_date', expiry)
          .maybeSingle();
      if (existing != null) {
        saved = Map<String, dynamic>.from(
          await _db
              .from('ingredient_batch')
              .update({
                ...payload,
                'qty_received': _qtyReceived(
                  item.copyWith(
                    qtyReceived: (existing['qty_received'] as num?)?.toDouble(),
                  ),
                ),
              })
              .eq('ing_batch_id', existing['ing_batch_id'])
              .select()
              .single(),
        );
      } else {
        saved = Map<String, dynamic>.from(
          await _db
              .from('ingredient_batch')
              .insert({
                ...payload,
                'qty_received': item.quantity <= 0 ? 0.0001 : item.quantity,
              })
              .select()
              .single(),
        );
      }
    }

    final skuRow = await _db
        .from('ingredients')
        .select('sku')
        .eq('ingredient_id', ingredientId)
        .maybeSingle();
    return item.copyWith(
      id: saved['ing_batch_id'] as String,
      ingredientId: ingredientId,
      sku: (skuRow?['sku'] as String?)?.trim().isNotEmpty == true
          ? (skuRow!['sku'] as String).trim()
          : item.sku,
      qtyReceived: (saved['qty_received'] as num).toDouble(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteLot(InventoryStockItem item) async {
    if (item.id == null) return;
    await _db.from('ingredient_batch').delete().eq('ing_batch_id', item.id!);
    final ingredientId = item.ingredientId;
    if (ingredientId == null) return;
    final remaining = await _db
        .from('ingredient_batch')
        .select('ing_batch_id')
        .eq('ingredient_id', ingredientId)
        .limit(1);
    if ((remaining as List).isNotEmpty) return;
    try {
      await _db.from('ingredients').delete().eq('ingredient_id', ingredientId);
    } catch (_) {
      // Keep the catalog row if recipes or production records still use it.
    }
    final imagePath = item.imagePath?.trim();
    if (imagePath != null && imagePath.isNotEmpty) {
      try {
        await _db.storage.from(productImageBucket).remove([imagePath]);
      } catch (_) {
        // Stock removal should still succeed if the image file is already gone.
      }
    }
  }

  @override
  Future<void> markInvoiceReceived(String invoiceNumber) async {
    try {
      await _db.from('received_invoice_numbers').insert({
        'invoice_number': invoiceNumber,
        'received_by': _db.auth.currentUser?.id,
      });
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow;
    }
  }

  Future<String> _upsertIngredient(InventoryStockItem item) async {
    final existing = item.ingredientId != null
        ? await _db
              .from('ingredients')
              .select('ingredient_id')
              .eq('ingredient_id', item.ingredientId!)
              .maybeSingle()
        : await _db
              .from('ingredients')
              .select('ingredient_id')
              .ilike('name', item.name)
              .maybeSingle();

    final payload = {
      'name': item.name,
      'unit_of_measure': item.unit,
      'current_unit_cost': item.unitPrice,
      'pack_label': item.packLabel,
      'category': item.category,
      'par_level': item.parLevel,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    if (existing != null) {
      final id = existing['ingredient_id'] as String;
      await _db.from('ingredients').update(payload).eq('ingredient_id', id);
      return id;
    }

    final inserted = await _db
        .from('ingredients')
        .insert({
          ...payload,
          'sku': await _nextIngredientCode(),
        })
        .select('ingredient_id')
        .single();
    return inserted['ingredient_id'] as String;
  }

  Future<String> _nextIngredientCode() async {
    final rows = await _db.from('ingredients').select('sku');
    return nextIngredientCode([
      for (final row in rows as List) ((row as Map)['sku'] as String?) ?? '',
    ]);
  }

  Future<List<InventoryStockItem>> _ensureIngredientCodes(
    List<InventoryStockItem> items,
  ) async {
    final assigned = <String, String>{};
    for (final item in items) {
      final key = item.ingredientId ?? item.name.toLowerCase();
      if (isIngredientCode(item.sku)) assigned[key] = item.sku;
    }

    final used = {
      for (final item in items)
        if (isIngredientCode(item.sku)) item.sku,
      ...assigned.values,
    };
    final updated = <InventoryStockItem>[];
    for (final item in items) {
      final key = item.ingredientId ?? item.name.toLowerCase();
      var code = assigned[key];
      if (code == null) {
        code = nextIngredientCode(used);
        assigned[key] = code;
        used.add(code);
        final ingredientId = item.ingredientId;
        if (ingredientId != null && ingredientId.isNotEmpty) {
          await _db
              .from('ingredients')
              .update({
                'sku': code,
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('ingredient_id', ingredientId);
        }
      }
      updated.add(item.sku == code ? item : item.copyWith(sku: code));
    }
    return updated;
  }

  InventoryStockItem _itemFromRow(Map<String, dynamic> row) {
    final ingredient = Map<String, dynamic>.from(
      (row['ingredients'] as Map?) ?? const {},
    );
    final unit = (ingredient['unit_of_measure'] as String?)?.trim();
    final packLabel = (ingredient['pack_label'] as String?)?.trim();
    final lot = (row['lot_number'] as String?)?.trim() ?? '';
    final expiryRaw = row['expiry_date'] as String?;
    final receivedRaw = row['received_date'] as String?;
    final updatedRaw =
        (row['updated_at'] as String?) ?? (ingredient['updated_at'] as String?);
    return InventoryStockItem(
      id: row['ing_batch_id'] as String?,
      ingredientId: row['ingredient_id'] as String?,
      name: (ingredient['name'] as String?)?.trim() ?? 'Ingredient',
      packLabel: (packLabel == null || packLabel.isEmpty)
          ? (unit ?? 'pcs')
          : packLabel,
      sku: (ingredient['sku'] as String?)?.trim() ?? '',
      category: ((ingredient['category'] as String?)?.trim().isNotEmpty ?? false)
          ? (ingredient['category'] as String).trim()
          : 'Dry Ingredients',
      quantity: (row['qty_remaining'] as num?)?.toDouble() ?? 0,
      unit: (unit == null || unit.isEmpty) ? 'pcs' : unit,
      parLevel: (ingredient['par_level'] as num?)?.toDouble() ?? 20,
      unitPrice:
          (row['unit_cost'] as num?)?.toDouble() ??
          (ingredient['current_unit_cost'] as num?)?.toDouble() ??
          0,
      updatedAt: updatedRaw == null
          ? DateTime.now()
          : DateTime.tryParse(updatedRaw) ?? DateTime.now(),
      batchLot: lot,
      expiry: expiryRaw == null
          ? DateTime(2027, 1, 1)
          : DateTime.tryParse(expiryRaw) ?? DateTime(2027, 1, 1),
      location: ((row['storage_location'] as String?)?.trim().isNotEmpty ?? false)
          ? (row['storage_location'] as String).trim()
          : 'Unassigned',
      supplier: (row['supplier_name'] as String?)?.trim() ?? '',
      qtyReceived: (row['qty_received'] as num?)?.toDouble(),
      imagePath: (ingredient['image_path'] as String?)?.trim(),
      receivedAt: receivedRaw == null
          ? DateTime.now()
          : DateTime.tryParse(receivedRaw) ?? DateTime.now(),
    );
  }

  @override
  String? imageUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return null;
    if (value.startsWith('http')) return value;
    return _db.storage.from(productImageBucket).getPublicUrl(value);
  }

  @override
  Future<InventoryStockItem> uploadProductImage({
    required InventoryStockItem item,
    required List<int> bytes,
    required String mimeType,
    required String fileName,
  }) async {
    validateProductImage(bytes: bytes, mimeType: mimeType, fileName: fileName);
    final ingredientId = item.ingredientId;
    if (ingredientId == null || ingredientId.isEmpty) {
      throw ProductImageException('Save the product before uploading an image.');
    }
    final mime = normalizeProductImageMime(mimeType, fileName);
    final path =
        '$ingredientId/${DateTime.now().millisecondsSinceEpoch}.${productImageExtension(mime)}';
    await _db.storage.from(productImageBucket).uploadBinary(
      path,
      Uint8List.fromList(bytes),
      fileOptions: FileOptions(contentType: mime, upsert: true),
    );
    await _db
        .from('ingredients')
        .update({
          'image_path': path,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('ingredient_id', ingredientId);
    final previous = item.imagePath?.trim();
    if (previous != null && previous.isNotEmpty && previous != path) {
      try {
        await _db.storage.from(productImageBucket).remove([previous]);
      } catch (_) {}
    }
    return item.copyWith(imagePath: path);
  }

  @override
  Future<InventoryStockItem> removeProductImage(InventoryStockItem item) async {
    final ingredientId = item.ingredientId;
    if (ingredientId != null && ingredientId.isNotEmpty) {
      await _db
          .from('ingredients')
          .update({
            'image_path': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('ingredient_id', ingredientId);
    }
    final previous = item.imagePath?.trim();
    if (previous != null && previous.isNotEmpty) {
      try {
        await _db.storage.from(productImageBucket).remove([previous]);
      } catch (_) {}
    }
    return item.copyWith(clearImagePath: true);
  }

  double _qtyReceived(InventoryStockItem item) {
    final received = item.qtyReceived ?? item.quantity;
    if (received > 0) return received < item.quantity ? item.quantity : received;
    return item.quantity <= 0 ? 0.0001 : item.quantity;
  }

  String _dateOnly(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}
