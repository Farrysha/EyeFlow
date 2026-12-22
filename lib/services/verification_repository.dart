// EyeFlow — FR-03 Production Verification: data access contract.
//
// Reads the team's live tables, written by FR-02:
//   production_logs         (prod_log_id, batch_no, status, logged_by, ...)
//   production_ingredients  (prod_log_id, ingredient_id, qty_used, ing_batch_id?)
// and shares the status vocabulary FR-06 already filters on
// ('Pending' | 'Verified' | 'Rejected').
//
//   VerificationProvider ──▶ VerificationRepository
//                             ├─ SupabaseVerificationRepository  (live)
//                             └─ InMemoryVerificationRepository  (demo + tests)
//
// WHY THE DECISION IS A SINGLE RPC
// Approving means: set the status, create the finished-goods batch and write an
// audit row. Rejecting means: set the status, reverse the provisional stock and
// write an audit row. Issued as separate client calls, a dropped connection
// half-way through would leave stock inconsistent, breaking NFR-01 and NFR-05.
// Both decisions therefore run as one transactional Postgres function, which is
// also what makes FR-03 exception 2 ("already actioned by another verifier")
// detectable instead of a silent overwrite. SQL in supabase/fr03_verification.sql.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/verification_models.dart';

abstract class VerificationRepository {
  /// FR-03 action step 1: records of one status, most recent first.
  Future<List<ProductionRecord>> fetchByStatus(
      VerificationStatus status, {
        int limit = 50,
      });

  /// FR-03 action step 2: one record with its consumed ingredients.
  Future<ProductionRecord> fetchDetail(String prodLogId);

  /// FR-03 action step 4 (UC-04.1).
  Future<DecisionOutcome> approve({
    required String prodLogId,
    required String verifierId,
  });

  /// FR-03 action step 5 (UC-04.2). [reason] is mandatory and already validated
  /// by the provider; the database enforces it again.
  Future<DecisionOutcome> reject({
    required String prodLogId,
    required String verifierId,
    required String reason,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Live implementation
// ─────────────────────────────────────────────────────────────────────────────

class SupabaseVerificationRepository implements VerificationRepository {
  SupabaseVerificationRepository({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  /// Columns FR-03 needs from FR-02's table.
  ///
  /// `ingredient_batch(...)` resolves through production_ingredients.ing_batch_id
  /// and yields null until FR-02 starts recording the lot; the screen handles
  /// either case. Supervisor and verifier names are NOT embedded here: both
  /// logged_by and verified_by point at profiles, and disambiguating a double
  /// join needs the exact FK constraint names, which differ between projects.
  /// _namesFor() fetches them in one extra query instead.
  static const _select = '''
prod_log_id,
batch_no,
product_id,
stage_name,
qty_produced,
qty_wasted,
wastage_reason,
status,
logged_by,
logged_at,
verified_by,
verified_at,
rejection_reason,
products(product_name),
production_ingredients(
  qty_used,
  ing_batch_id,
  ingredients(name, unit_of_measure),
  ingredient_batch(lot_number, expiry_date)
)
''';

  @override
  Future<List<ProductionRecord>> fetchByStatus(
      VerificationStatus status, {
        int limit = 50,
      }) async {
    final rows = await _db
        .from('production_logs')
        .select(_select)
        .eq('status', statusToDb(status))
        .order('logged_at', ascending: false)
        .limit(limit);

    final names = await _namesFor(rows);
    return rows
        .map<ProductionRecord>((r) => ProductionRecord.fromMap(r, names: names))
        .toList();
  }

  @override
  Future<ProductionRecord> fetchDetail(String prodLogId) async {
    final row = await _db
        .from('production_logs')
        .select(_select)
        .eq('prod_log_id', prodLogId)
        .single();
    final names = await _namesFor([row]);
    return ProductionRecord.fromMap(row, names: names);
  }

  /// user_id -> full_name for every supervisor and verifier in [rows].
  /// A failure here costs only the display names, never the records.
  Future<Map<String, String>> _namesFor(List<Map<String, dynamic>> rows) async {
    final ids = <String>{
      for (final r in rows) ...[
        if (r['logged_by'] != null) r['logged_by'].toString(),
        if (r['verified_by'] != null) r['verified_by'].toString(),
      ],
    };
    if (ids.isEmpty) return const {};
    try {
      final profiles = await _db
          .from('profiles')
          .select('user_id, full_name')
          .inFilter('user_id', ids.toList());
      return {
        for (final p in profiles)
          p['user_id'].toString(): (p['full_name'] ?? '').toString(),
      };
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<DecisionOutcome> approve({
    required String prodLogId,
    required String verifierId,
  }) {
    return _decide('fr03_approve_production_log', {'p_log_id': prodLogId});
  }

  @override
  Future<DecisionOutcome> reject({
    required String prodLogId,
    required String verifierId,
    required String reason,
  }) {
    return _decide('fr03_reject_production_log', {
      'p_log_id': prodLogId,
      'p_reason': reason,
    });
  }

  /// The function returns one of: 'ok', 'already_actioned', 'unauthorised'.
  /// The verifier's id is taken from auth.uid() inside the function rather than
  /// from the client, so it cannot be spoofed (NFR-02, NFR-05).
  Future<DecisionOutcome> _decide(String fn, Map<String, dynamic> params) async {
    try {
      final result = await _db.rpc<dynamic>(fn, params: params);
      return switch (result?.toString()) {
        'ok' => DecisionOutcome.ok,
        'already_actioned' => DecisionOutcome.alreadyActioned,
        'unauthorised' => DecisionOutcome.unauthorised,
        _ => DecisionOutcome.networkError,
      };
    } on PostgrestException catch (e) {
      // RLS or a role check refusing the call, rather than a dropped connection.
      final code = e.code ?? '';
      if (code == '42501' || code == 'PGRST301') {
        return DecisionOutcome.unauthorised;
      }
      return DecisionOutcome.networkError;
    } catch (_) {
      return DecisionOutcome.networkError;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// In-memory stub — demo mode and unit tests, no network
// ─────────────────────────────────────────────────────────────────────────────

/// Behaves like the live repository: approving or rejecting an already-actioned
/// record returns [DecisionOutcome.alreadyActioned], exactly as the database
/// guard does. Used by `VerificationPage.demo()` and by the unit tests.
class InMemoryVerificationRepository implements VerificationRepository {
  InMemoryVerificationRepository({
    List<ProductionRecord>? seed,
    this.latency = Duration.zero,
  }) : _records = List<ProductionRecord>.from(seed ?? sampleRecords());

  final List<ProductionRecord> _records;
  final Duration latency;

  List<ProductionRecord> get all => List.unmodifiable(_records);

  @override
  Future<List<ProductionRecord>> fetchByStatus(
      VerificationStatus status, {
        int limit = 50,
      }) async {
    await _wait();
    final matching = _records.where((r) => r.status == status).toList()
      ..sort((a, b) {
        final at = a.loggedAt ?? DateTime(0);
        final bt = b.loggedAt ?? DateTime(0);
        return bt.compareTo(at); // most recent first
      });
    return matching.take(limit).toList();
  }

  @override
  Future<ProductionRecord> fetchDetail(String prodLogId) async {
    await _wait();
    return _records.firstWhere((r) => r.prodLogId == prodLogId);
  }

  @override
  Future<DecisionOutcome> approve({
    required String prodLogId,
    required String verifierId,
  }) async {
    return _apply(
      prodLogId,
          (r) => r.copyWith(
        status: VerificationStatus.verified,
        verifiedBy: verifierId,
        verifiedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<DecisionOutcome> reject({
    required String prodLogId,
    required String verifierId,
    required String reason,
  }) async {
    return _apply(
      prodLogId,
          (r) => r.copyWith(
        status: VerificationStatus.rejected,
        verifiedBy: verifierId,
        verifiedAt: DateTime.now(),
        rejectionReason: reason,
      ),
    );
  }

  Future<DecisionOutcome> _apply(
      String prodLogId,
      ProductionRecord Function(ProductionRecord) change,
      ) async {
    await _wait();
    final i = _records.indexWhere((r) => r.prodLogId == prodLogId);
    if (i < 0) return DecisionOutcome.alreadyActioned;
    // Mirrors the database guard `WHERE status = 'Pending'`.
    if (!_records[i].isPending) return DecisionOutcome.alreadyActioned;
    _records[i] = change(_records[i]);
    return DecisionOutcome.ok;
  }

  Future<void> _wait() =>
      latency == Duration.zero ? Future<void>.value() : Future<void>.delayed(latency);

  /// Sample entries shaped like FR-02's output, including batch numbers in its
  /// PRD-yyyymmdd-XXXX format and one line with no lot recorded.
  static List<ProductionRecord> sampleRecords() {
    final now = DateTime.now();
    return [
      ProductionRecord(
        prodLogId: '11111111-1111-4111-8111-111111111111',
        batchNo: 'PRD-20261221-4F7Q',
        productId: 'P-001',
        productName: 'Cheese Puffs',
        stageName: 'Baking',
        qtyProduced: 480,
        qtyWasted: 12,
        wastageReason: 'Trimmed edges at the cutter',
        status: VerificationStatus.pending,
        loggedBy: 'SUP-01',
        loggedByName: 'Amirul Asyraf',
        loggedAt: now.subtract(const Duration(minutes: 25)),
        consumed: [
          ConsumedBatch(
            ingredientName: 'Wheat Flour',
            qtyConsumed: 42.5,
            unit: 'kg',
            ingBatchId: 'IB-7781',
            lotNumber: 'LOT-WF-2611',
            expiryDate: now.add(const Duration(days: 120)),
          ),
          const ConsumedBatch(
            ingredientName: 'Cheese Powder',
            qtyConsumed: 8,
            unit: 'kg',
          ), // no lot recorded yet
        ],
      ),
      ProductionRecord(
        prodLogId: '22222222-2222-4222-8222-222222222222',
        batchNo: 'PRD-20261221-9K2M',
        productId: 'P-002',
        productName: 'Corn Curls',
        stageName: 'Mixing',
        qtyProduced: 320,
        qtyWasted: 25,
        wastageReason: 'Mixer overflow',
        status: VerificationStatus.pending,
        loggedBy: 'SUP-02',
        loggedByName: 'Daniel Abdul Manap',
        loggedAt: now.subtract(const Duration(hours: 2)),
        consumed: [
          ConsumedBatch(
            ingredientName: 'Corn Grits',
            qtyConsumed: 60,
            unit: 'kg',
            ingBatchId: 'IB-7760',
            lotNumber: 'LOT-CG-2588',
            expiryDate: now.add(const Duration(days: 200)),
          ),
          ConsumedBatch(
            ingredientName: 'Palm Oil',
            qtyConsumed: 14.25,
            unit: 'L',
            ingBatchId: 'IB-7799',
            lotNumber: 'LOT-PO-2571',
            expiryDate: now.subtract(const Duration(days: 3)), // expired
          ),
        ],
      ),
      ProductionRecord(
        prodLogId: '33333333-3333-4333-8333-333333333333',
        batchNo: 'PRD-20261220-7XB3',
        productId: 'P-003',
        productName: 'Potato Sticks',
        stageName: 'Packed',
        qtyProduced: 600,
        qtyWasted: 0,
        status: VerificationStatus.pending,
        loggedBy: 'SUP-01',
        loggedByName: 'Amirul Asyraf',
        loggedAt: now.subtract(const Duration(hours: 6)),
        consumed: [
          ConsumedBatch(
            ingredientName: 'Potato Flakes',
            qtyConsumed: 95,
            unit: 'kg',
            ingBatchId: 'IB-7712',
            lotNumber: 'LOT-PF-2544',
            expiryDate: now.add(const Duration(days: 80)),
          ),
        ],
      ),
      ProductionRecord(
        prodLogId: '44444444-4444-4444-8444-444444444444',
        batchNo: 'PRD-20261220-2QH8',
        productId: 'P-001',
        productName: 'Cheese Puffs',
        stageName: 'Cooling',
        qtyProduced: 450,
        qtyWasted: 5,
        status: VerificationStatus.verified,
        loggedBy: 'SUP-02',
        loggedByName: 'Daniel Abdul Manap',
        loggedAt: now.subtract(const Duration(days: 1, hours: 3)),
        verifiedBy: 'VER-01',
        verifiedByName: 'Farrysha Qashryna',
        verifiedAt: now.subtract(const Duration(days: 1, hours: 1)),
        consumed: [
          ConsumedBatch(
            ingredientName: 'Wheat Flour',
            qtyConsumed: 40,
            unit: 'kg',
            ingBatchId: 'IB-7690',
            lotNumber: 'LOT-WF-2599',
            expiryDate: now.add(const Duration(days: 110)),
          ),
        ],
      ),
      ProductionRecord(
        prodLogId: '55555555-5555-4555-8555-555555555555',
        batchNo: 'PRD-20261219-5TL1',
        productId: 'P-004',
        productName: 'Spicy Rings',
        stageName: 'Prep',
        qtyProduced: 200,
        qtyWasted: 48,
        wastageReason: 'Seasoning clumped',
        status: VerificationStatus.rejected,
        loggedBy: 'SUP-01',
        loggedByName: 'Amirul Asyraf',
        loggedAt: now.subtract(const Duration(days: 2)),
        verifiedBy: 'VER-01',
        verifiedByName: 'Farrysha Qashryna',
        verifiedAt: now.subtract(const Duration(days: 2)).add(const Duration(hours: 2)),
        rejectionReason:
        'Wastage of 48 units is far above the usual range for this stage. '
            'Please recount and resubmit with the correct figure.',
        consumed: [
          ConsumedBatch(
            ingredientName: 'Seasoning Powder',
            qtyConsumed: 6.5,
            unit: 'kg',
            ingBatchId: 'IB-7655',
            lotNumber: 'LOT-SP-2520',
            expiryDate: now.add(const Duration(days: 30)),
          ),
        ],
      ),
    ];
  }
}