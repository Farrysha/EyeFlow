// FR-07: inventory cache + offline queue around the Supabase store.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventory_stock.dart';
import 'inventory_store.dart';

class OfflineInventoryStore implements InventoryStore {
  OfflineInventoryStore({InventoryStore? remote, String? Function()? userId})
    : _remote = remote ?? SupabaseInventoryStore(),
      _userId = userId ?? (() => Supabase.instance.client.auth.currentUser?.id);

  final InventoryStore _remote;
  final String? Function() _userId;

  /// Shared by all instances so the page and background sync never overlap.
  static Future<void> _lock = Future.value();

  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _lock.then((_) => action());
    _lock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  String get _cacheKey => 'inventory_cache_v1_${_userId()}';
  String get _queueKey => 'inventory_queue_v1_${_userId()}';
  String get _aliasKey => 'inventory_alias_v1_${_userId()}';

  @override
  Future<InventorySnapshot> load() => _locked(() async {
    await _flush();
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> data;
    try {
      final s = await _remote.load();
      data = {
        'items': s.items.map(_toJson).toList(),
        'invoices': s.receivedInvoiceNumbers.toList(),
      };
      await prefs.setString(_cacheKey, jsonEncode(data));
    } on PostgrestException {
      rethrow;
    } catch (_) {
      final cached = prefs.getString(_cacheKey);
      if (cached == null) rethrow;
      data = jsonDecode(cached) as Map<String, dynamic>;
    }
    final items = {
      for (final j in data['items'] as List)
        j['id'] as String?: _fromJson(j as Map<String, dynamic>),
    };
    final invoices = {...(data['invoices'] as List).cast<String>()};
    // Show changes that are still waiting on top of the server/cached copy.
    for (final op in await _read()) {
      if (op['error'] != null) continue;
      if (op['type'] == 'invoice') {
        invoices.add(op['number'] as String);
        continue;
      }
      final item = _fromJson(op['item'] as Map<String, dynamic>);
      if (op['type'] == 'delete') {
        items.remove(item.id);
      } else {
        items[item.id] = item;
      }
    }
    return InventorySnapshot(
      items: items.values.toList(),
      receivedInvoiceNumbers: invoices,
    );
  });

  @override
  Future<InventoryStockItem> saveLot(InventoryStockItem item) =>
      _locked(() async {
        final prefs = await SharedPreferences.getInstance();
        final aliases = _decodeMap(prefs.getString(_aliasKey));
        final id =
            aliases[item.id] as String? ??
            item.id ??
            'local-${DateTime.now().microsecondsSinceEpoch}';
        final local = item.copyWith(id: id);
        return await _submit({'type': 'save', 'item': _toJson(local)}) ?? local;
      });

  @override
  Future<void> deleteLot(InventoryStockItem item) => _locked(() async {
    if (item.id == null) return;
    final prefs = await SharedPreferences.getInstance();
    final id = _decodeMap(prefs.getString(_aliasKey))[item.id] as String?;
    await _submit({
      'type': 'delete',
      'item': _toJson(item.copyWith(id: id ?? item.id)),
    });
  });

  @override
  Future<void> markInvoiceReceived(String invoiceNumber) => _locked(() async {
    await _submit({'type': 'invoice', 'number': invoiceNumber});
  });

  /// Sends queued changes. Returns how many were sent.
  Future<int> sync() => _locked(() async => (await _flush()).$1);

  /// Queues [op] behind older changes, then tries to send. Returns the server's
  /// copy if it was sent; throws if the server rejected this particular change.
  Future<InventoryStockItem?> _submit(Map<String, dynamic> op) async {
    final key = '${DateTime.now().microsecondsSinceEpoch}';
    await _write([...await _read(), {...op, 'key': key}]);
    final (_, saved, errors) = await _flush();
    final error = errors[key];
    if (error != null) {
      await _write((await _read())..removeWhere((o) => o['key'] == key));
      throw error;
    }
    return saved[key];
  }

  Future<(int, Map<String, InventoryStockItem>, Map<String, Object>)>
  _flush() async {
    final saved = <String, InventoryStockItem>{};
    final errors = <String, Object>{};
    var sent = 0;
    if (_userId() == null) return (sent, saved, errors);
    final queue = await _read();
    for (var i = 0; i < queue.length;) {
      final op = queue[i];
      if (op['error'] != null) {
        i++;
        continue;
      }
      try {
        if (op['type'] == 'invoice') {
          await _remote.markInvoiceReceived(op['number'] as String);
        } else {
          final item = _fromJson(op['item'] as Map<String, dynamic>);
          final isLocal = item.id!.startsWith('local-');
          if (op['type'] == 'delete') {
            // A local id here means its create was rejected: nothing to delete.
            if (!isLocal) await _remote.deleteLot(item);
          } else {
            final result = await _remote.saveLot(
              isLocal ? item.copyWith(clearId: true) : item,
            );
            saved[op['key'] as String] = result;
            if (isLocal) await _replaceId(queue, item.id!, result);
          }
        }
        queue.removeAt(i);
        sent++;
      } on PostgrestException catch (e) {
        // Rejected by the server: keep it on the phone, don't retry forever.
        op['error'] = e.message;
        errors[op['key'] as String] = e;
        i++;
      } catch (_) {
        break; // still offline
      }
      await _write(queue);
    }
    return (sent, saved, errors);
  }

  Future<void> _replaceId(
    List<Map<String, dynamic>> queue,
    String localId,
    InventoryStockItem result,
  ) async {
    for (final op in queue) {
      final item = op['item'] as Map<String, dynamic>?;
      if (item != null && item['id'] == localId) {
        item['id'] = result.id;
        item['ingredientId'] = result.ingredientId;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final aliases = _decodeMap(prefs.getString(_aliasKey));
    aliases[localId] = result.id;
    await prefs.setString(_aliasKey, jsonEncode(aliases));
  }

  Map<String, dynamic> _decodeMap(String? raw) =>
      raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_queueKey);
    return raw == null
        ? []
        : (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  Future<void> _write(List<Map<String, dynamic>> queue) async {
    await (await SharedPreferences.getInstance()).setString(
      _queueKey,
      jsonEncode(queue),
    );
  }

  Map<String, dynamic> _toJson(InventoryStockItem i) => {
    'id': i.id,
    'ingredientId': i.ingredientId,
    'name': i.name,
    'packLabel': i.packLabel,
    'sku': i.sku,
    'category': i.category,
    'quantity': i.quantity,
    'unit': i.unit,
    'parLevel': i.parLevel,
    'unitPrice': i.unitPrice,
    'updatedAt': i.updatedAt.toIso8601String(),
    'batchLot': i.batchLot,
    'expiry': i.expiry.toIso8601String(),
    'location': i.location,
    'supplier': i.supplier,
    'qtyReceived': i.qtyReceived,
    'imagePath': i.imagePath,
    'receivedAt': i.receivedAt.toIso8601String(),
  };

  InventoryStockItem _fromJson(Map<String, dynamic> j) => InventoryStockItem(
    id: j['id'],
    ingredientId: j['ingredientId'],
    name: j['name'],
    packLabel: j['packLabel'],
    sku: j['sku'],
    category: j['category'],
    quantity: (j['quantity'] as num).toDouble(),
    unit: j['unit'],
    parLevel: (j['parLevel'] as num).toDouble(),
    unitPrice: (j['unitPrice'] as num).toDouble(),
    updatedAt: DateTime.parse(j['updatedAt']),
    batchLot: j['batchLot'],
    expiry: DateTime.parse(j['expiry']),
    location: j['location'],
    supplier: j['supplier'],
    qtyReceived: (j['qtyReceived'] as num?)?.toDouble(),
    imagePath: j['imagePath'],
    receivedAt: DateTime.parse(j['receivedAt']),
  );

  // Images need a connection; they are not queued.
  @override
  String? imageUrl(String? path) => _remote.imageUrl(path);

  @override
  Future<InventoryStockItem> uploadProductImage({
    required InventoryStockItem item,
    required List<int> bytes,
    required String mimeType,
    required String fileName,
  }) => _remote.uploadProductImage(
    item: item,
    bytes: bytes,
    mimeType: mimeType,
    fileName: fileName,
  );

  @override
  Future<InventoryStockItem> removeProductImage(InventoryStockItem item) =>
      _remote.removeProductImage(item);
}
