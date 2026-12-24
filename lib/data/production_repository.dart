// Production tracking data (FR-02) with an offline queue (FR-07).
//
// • Products, ingredients and recipes come from Supabase and are cached on the
//   phone, so the form still works without internet.
// • Submitting calls the `submit_production` database function. If the phone
//   is offline, the record is kept in a local queue and sent automatically
//   (retried every 20 s while the Production page is open, or "Sync now").
//
// Tables/functions used are created by
// supabase/migrations/20261221000000_production_and_reports.sql

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

/// Production stages in order. Kept in sync with the BOM page so recipe stages
/// and production stages match.
const productionStages = ['Prep', 'Mixing', 'Baking', 'Cooling', 'Packed'];

/// One production record as entered on the Production page.
class ProductionSubmission {
  ProductionSubmission({
    String? id,
    required this.batchNo,
    required this.productId,
    required this.stage,
    required this.outputQty,
    required this.wastedQty,
    this.wastageReason,
    required this.ingredients,
    this.batchIds = const {},
    DateTime? recordedAt,
  }) : id = id ?? newUuid(),
       recordedAt = recordedAt ?? DateTime.now();

  final String id;
  final String batchNo;
  final String productId;
  final String stage;
  final int outputQty;
  final int wastedQty;
  final String? wastageReason;

  /// ingredientId -> quantity used
  final Map<String, double> ingredients;

  /// ingredientId -> ing_batch_id of the lot it was taken from (FR-02 AC-02)
  final Map<String, String> batchIds;
  final DateTime recordedAt;

  Map<String, dynamic> toPayload() => {
    'log': {
      'prod_log_id': id,
      'batch_no': batchNo,
      'product_id': productId,
      'stage_name': stage,
      'qty_produced': outputQty,
      'qty_wasted': wastedQty,
      'wastage_reason': wastageReason,
      'logged_at': recordedAt.toUtc().toIso8601String(),
    },
    'ingredients': [
      for (final e in ingredients.entries)
        {
          'ingredient_id': e.key,
          'qty_used': e.value,
          'ing_batch_id': batchIds[e.key],
        },
    ],
  };

  factory ProductionSubmission.fromPayload(Map<String, dynamic> p) {
    final log = p['log'] as Map<String, dynamic>;
    return ProductionSubmission(
      id: log['prod_log_id'],
      batchNo: log['batch_no'],
      productId: log['product_id'].toString(),
      stage: log['stage_name'],
      outputQty: log['qty_produced'],
      wastedQty: log['qty_wasted'] ?? 0,
      wastageReason: log['wastage_reason'],
      recordedAt: DateTime.parse(log['logged_at']).toLocal(),
      ingredients: {
        for (final i in (p['ingredients'] as List))
          i['ingredient_id'].toString(): (i['qty_used'] as num).toDouble(),
      },
      batchIds: {
        for (final i in (p['ingredients'] as List))
          if (i['ing_batch_id'] != null)
            i['ingredient_id'].toString(): i['ing_batch_id'].toString(),
      },
    );
  }
}

/// One ingredient lot in stock (ingredient_batch, created by FR-04).
class IngredientLot {
  const IngredientLot({
    required this.id,
    required this.ingredientId,
    required this.lotNumber,
    required this.qtyRemaining,
    this.expiryDate,
  });

  final String id, ingredientId, lotNumber;
  final double qtyRemaining;
  final DateTime? expiryDate;

  bool isExpired(DateTime today) =>
      expiryDate != null &&
      expiryDate!.isBefore(DateTime(today.year, today.month, today.day));

  factory IngredientLot.fromMap(Map<String, dynamic> m) => IngredientLot(
    id: m['ing_batch_id'].toString(),
    ingredientId: m['ingredient_id'].toString(),
    lotNumber: m['lot_number']?.toString() ?? '-',
    qtyRemaining: (m['qty_remaining'] as num?)?.toDouble() ?? 0,
    expiryDate: m['expiry_date'] == null
        ? null
        : DateTime.tryParse(m['expiry_date'].toString()),
  );
}

/// A batch shown in the work-in-progress list (FR-02 output): its record at
/// the last stage it was submitted for.
class WorkInProgressItem {
  const WorkInProgressItem({
    required this.batchNo,
    required this.productId,
    required this.stage,
    required this.productName,
    required this.qtyProduced,
    required this.status,
    required this.loggedAt,
  });

  final String batchNo, productId, stage, productName, status;
  final int qtyProduced;
  final DateTime loggedAt;

  factory WorkInProgressItem.fromMap(Map<String, dynamic> m) =>
      WorkInProgressItem(
        batchNo: m['batch_no']?.toString() ?? '',
        productId: m['product_id']?.toString() ?? '',
        stage: m['stage_name']?.toString() ?? '',
        productName:
            (m['products'] as Map<String, dynamic>?)?['product_name'] ?? '',
        qtyProduced: (m['qty_produced'] as num?)?.toInt() ?? 0,
        status: m['status']?.toString() ?? 'Pending',
        loggedAt:
            DateTime.tryParse(m['logged_at']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
      );
}

enum SubmitOutcome { saved, queued }

class ProductionRepository {
  ProductionRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db => client ?? Supabase.instance.client;

  static const _queueKey = 'production_queue_v1';
  static const _productsKey = 'cache_products_v1';
  static const _ingredientsKey = 'cache_ingredients_v1';
  static const _bomKey = 'cache_bom_v1';
  static const _batchesKey = 'cache_batches_v1';

  // ── master data (online first, cached copy when offline) ───────────────────
  Future<List<Product>> loadProducts() async {
    final rows = await _cached(
      _productsKey,
      () => _db.from('products').select().order('product_name'),
    );
    return rows.map((e) => Product.fromMap(e)).toList();
  }

  Future<List<Ingredient>> loadIngredients() async {
    final rows = await _cached(
      _ingredientsKey,
      () => _db.from('ingredients').select().order('name'),
    );
    return rows.map((e) => Ingredient.fromMap(e)).toList();
  }

  /// Recipe lines for every product; cached together so offline works
  Future<Map<String, List<BomLine>>> loadBom() async {
    final rows = await _cached(
      _bomKey,
      () => _db
          .from('bom_recipe')
          .select(
            'product_id, ingredient_id, stage_name, qty_required_per_unit',
          ),
    );
    final result = <String, List<BomLine>>{};
    for (final r in rows) {
      result
          .putIfAbsent(r['product_id'].toString(), () => [])
          .add(BomLine.fromMap(r));
    }
    return result;
  }

  // Lots that still have stock, grouped by ingredient, soonest expiry first
  Future<Map<String, List<IngredientLot>>> loadBatches() async {
    final rows = await _cached(
      _batchesKey,
      () => _db
          .from('ingredient_batch')
          .select(
            'ing_batch_id, ingredient_id, lot_number, qty_remaining, expiry_date',
          )
          .gt('qty_remaining', 0),
    );
    final result = <String, List<IngredientLot>>{};
    for (final r in rows) {
      final lot = IngredientLot.fromMap(r);
      result.putIfAbsent(lot.ingredientId, () => []).add(lot);
    }
    for (final lots in result.values) {
      lots.sort((a, b) {
        if (a.expiryDate == null) return 1;
        if (b.expiryDate == null) return -1;
        return a.expiryDate!.compareTo(b.expiryDate!);
      });
    }
    return result;
  }

  /// FR-02 output: the work-in-progress list for a stage – this
  /// supervisor's batches whose latest record is at that stage, newest first.
  /// Verified batches stay listed until they continue to the next stage;
  /// at the last stage only the ones waiting for verification are shown.
  Future<List<WorkInProgressItem>> loadWorkInProgress(String stage) async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) return const [];
    final rows = await _db
        .from('production_logs')
        .select(
          'batch_no, product_id, stage_name, qty_produced, status, logged_at, '
          'products(product_name)',
        )
        .eq('stage_name', stage)
        .inFilter('status', [
          'Pending',
          if (stage != productionStages.last) 'Verified',
        ])
        .eq('logged_by', userId)
        .order('logged_at', ascending: false)
        .limit(50);
    final items = [
      for (final r in rows as List)
        WorkInProgressItem.fromMap(Map<String, dynamic>.from(r as Map)),
    ];
    if (items.isEmpty) return items;

    final records = await _db
        .from('production_logs')
        .select('batch_no, stage_name')
        .inFilter('batch_no', [for (final i in items) i.batchNo])
        .neq('status', 'Rejected');
    return stillAtStage(items, [
      for (final r in records as List)
        (r['batch_no'].toString(), r['stage_name'].toString()),
      // records still waiting on this phone count too
      for (final e in await _readQueue())
        if (e['flagged'] != true)
          (e['log']['batch_no'].toString(), e['log']['stage_name'].toString()),
    ]);
  }

  // Leaves out batches that already have a record at a later stage.
  // [records] are (batch number, stage) pairs.
  static List<WorkInProgressItem> stillAtStage(
    List<WorkInProgressItem> items,
    List<(String, String)> records,
  ) => [
    for (final i in items)
      if (!records.any(
        (r) =>
            r.$1 == i.batchNo &&
            productionStages.indexOf(r.$2) > productionStages.indexOf(i.stage),
      ))
        i,
  ];

  Future<List<Map<String, dynamic>>> _cached(
    String key,
    Future<List<dynamic>> Function() fetch,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final rows = (await fetch()).cast<Map<String, dynamic>>();
      await prefs.setString(key, jsonEncode(rows));
      return rows;
    } on PostgrestException {
      rethrow; // server said no – a cached copy would hide the real problem
    } catch (_) {
      final cached = prefs.getString(key);
      if (cached == null) rethrow;
      return (jsonDecode(cached) as List).cast<Map<String, dynamic>>();
    }
  }

  // ── submit + offline queue ─────────────────────────────────────────────────
  /// Saves the record. Returns [SubmitOutcome.queued] when there is no
  /// connection (the record is stored on the phone and sent later).
  /// Throws [PostgrestException] when the server rejects the record.
  Future<SubmitOutcome> submit(ProductionSubmission s) async {
    try {
      await send(s.toPayload());
      return SubmitOutcome.saved;
    } on PostgrestException {
      rethrow;
    } catch (_) {
      await _enqueue(s.toPayload());
      return SubmitOutcome.queued;
    }
  }

  /// Sends one record to Supabase. Tests override this to simulate the
  /// server or a lost connection.
  @protected
  Future<void> send(Map<String, dynamic> payload) =>
      _db.rpc('submit_production', params: {'payload': payload});

  Future<List<Map<String, dynamic>>> _readQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  Future<void> _writeQueue(List<Map<String, dynamic>> q) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueKey, jsonEncode(q));
  }

  Future<void> _enqueue(Map<String, dynamic> payload) async {
    final q = await _readQueue();
    q.add(payload);
    await _writeQueue(q);
  }

  /// Sends queued records oldest first (FR-07). Stops at the first
  /// connection problem and keeps the rest for next time.
  /// A record the server rejects (e.g. a conflict) is NOT deleted: it stays on
  /// the phone, flagged for review, and is skipped by later syncs.
  Future<SyncResult> syncQueue() =>
      _inFlight ??= _syncQueue().whenComplete(() => _inFlight = null);

  /// Stops the page and background sync from sending the same queue at once.
  static Future<SyncResult>? _inFlight;

  Future<SyncResult> _syncQueue() async {
    var sent = 0, newlyFlagged = 0;
    for (final entry in await _readQueue()) {
      if (entry['flagged'] == true) continue;
      String? rejected;
      try {
        await send(_payloadOf(entry));
      } on PostgrestException catch (e) {
        rejected = e.message;
      } catch (_) {
        break; // still offline
      }
      // Read again: a new record may have been queued while we were sending.
      final latest = await _readQueue();
      final i = latest.indexWhere(
        (e) => e['log']['prod_log_id'] == entry['log']['prod_log_id'],
      );
      if (i == -1) continue;
      if (rejected == null) {
        latest.removeAt(i);
        sent++;
      } else {
        latest[i] = {...latest[i], 'flagged': true, 'error': rejected};
        newlyFlagged++;
      }
      await _writeQueue(latest);
    }
    final q = await _readQueue();
    return SyncResult(
      sent: sent,
      newlyFlagged: newlyFlagged,
      waiting: q.where((e) => e['flagged'] != true).length,
      flagged: q.where((e) => e['flagged'] == true).length,
    );
  }

  /// Queue entries carry 'flagged'/'error' next to the payload keys.
  Map<String, dynamic> _payloadOf(Map<String, dynamic> e) => {
    'log': e['log'],
    'ingredients': e['ingredients'],
  };

  /// Records flagged for review, with the server's error message.
  Future<List<(ProductionSubmission, String)>> flaggedRecords() async => [
    for (final e in await _readQueue())
      if (e['flagged'] == true)
        (ProductionSubmission.fromPayload(e), e['error']?.toString() ?? ''),
  ];

  /// Removes one flagged record from the phone (after the user reviewed it).
  Future<void> discardFlagged(String id) async {
    final q = await _readQueue();
    q.removeWhere((e) => e['flagged'] == true && e['log']['prod_log_id'] == id);
    await _writeQueue(q);
  }

  /// e.g. PRD-20261221-4F7Q. Made on the phone so it also works offline.
  static String newBatchNo([DateTime? now]) {
    final d = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    final suffix = List.generate(4, (_) => chars[rnd.nextInt(chars.length)]);
    return 'PRD-${d.year}${two(d.month)}${two(d.day)}-${suffix.join()}';
  }
}

class SyncResult {
  const SyncResult({
    required this.sent,
    required this.newlyFlagged,
    required this.waiting,
    required this.flagged,
  });

  /// sent now / rejected now / still waiting for a connection / need review
  final int sent, newlyFlagged, waiting, flagged;
}

/// Random (version 4) UUID, so a record keeps the same id while queued and a
/// re-send can never create a duplicate.
String newUuid() {
  final rnd = Random.secure();
  final b = List<int>.generate(16, (_) => rnd.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
