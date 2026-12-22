// EyeFlow — FR-03 Production Verification: data models.
//
// Module owner: FR-03 (Production Verification), screens UI-05 / UI-06, UC-04.
// Rows written by FR-02 (Production Tracking) are READ here, never written.
//
// Mapped to the team's live schema, not to the ERD's table names:
//   production_logs         -> ProductionRecord
//   production_ingredients  -> ConsumedBatch
// production_logs already carries status, logged_by, verified_by, verified_at
// and rejection_reason, so FR-03 adds no columns to FR-02's table.
//
// The one gap: production_ingredients records which INGREDIENT was used, not
// which LOT. ing_batch_id is read here as optional so the screen works either
// way — see docs/fr03_verification_contract.md, section 3.

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Status (production_logs.status: 'Pending' | 'Verified' | 'Rejected')
// FR-06 already filters on these exact values in supabase_reports_repository.
// ─────────────────────────────────────────────────────────────────────────────

enum VerificationStatus { pending, verified, rejected }

String statusToDb(VerificationStatus s) => switch (s) {
  VerificationStatus.pending => 'Pending',
  VerificationStatus.verified => 'Verified',
  VerificationStatus.rejected => 'Rejected',
};

/// Tolerant of case and of an unknown value, which falls back to Pending so a
/// record is never silently dropped out of the verification queue.
VerificationStatus statusFromDb(String? s) => switch (s?.toLowerCase()) {
  'verified' => VerificationStatus.verified,
  'rejected' => VerificationStatus.rejected,
  _ => VerificationStatus.pending,
};

String statusLabel(VerificationStatus s) => switch (s) {
  VerificationStatus.pending => 'Pending',
  VerificationStatus.verified => 'Verified',
  VerificationStatus.rejected => 'Rejected',
};

/// NFR-07 / SRS 3.1.1: colour is never the only carrier of meaning, so every
/// status also has an icon and a text label.
IconData statusIcon(VerificationStatus s) => switch (s) {
  VerificationStatus.pending => Icons.hourglass_empty,
  VerificationStatus.verified => Icons.check_circle_outline,
  VerificationStatus.rejected => Icons.cancel_outlined,
};

// ─────────────────────────────────────────────────────────────────────────────
// Outcome of an approve / reject attempt
// ─────────────────────────────────────────────────────────────────────────────

/// One value per exception flow in FR-03 (Table 3.5), plus [ok].
enum DecisionOutcome {
  /// The decision was committed.
  ok,

  /// Another verifier actioned the record first (FR-03 exception 2).
  alreadyActioned,

  /// Caller is not Verification Staff (FR-03 exception 3).
  unauthorised,

  /// No connection, timeout or server error (FR-03 exception 4).
  networkError,
}

// ─────────────────────────────────────────────────────────────────────────────
// One line of production_ingredients
// ─────────────────────────────────────────────────────────────────────────────

/// An ingredient consumed by a production entry.
///
/// [ingBatchId], [lotNumber] and [expiryDate] are null while FR-02 records only
/// the ingredient. When FR-02 starts recording the lot as well, the same screen
/// shows the lot number and expiry, and a rejection can reverse that batch's
/// remaining quantity (FR-03 action step 5, BR-02, NFR-05).
@immutable
class ConsumedBatch {
  const ConsumedBatch({
    required this.ingredientName,
    required this.qtyConsumed,
    required this.unit,
    this.ingBatchId,
    this.lotNumber,
    this.expiryDate,
  });

  final String ingredientName;
  final double qtyConsumed;
  final String unit;

  final String? ingBatchId;
  final String? lotNumber;
  final DateTime? expiryDate;

  /// True once FR-02 records which lot was drawn from.
  bool get hasLot => ingBatchId != null;

  bool get isExpired =>
      expiryDate != null && expiryDate!.isBefore(DateTime.now());

  /// Shaped for the nested PostgREST select in SupabaseVerificationRepository.
  factory ConsumedBatch.fromMap(Map<String, dynamic> m) {
    final ingredient = _asMap(m['ingredients']);
    final batch = _asMap(m['ingredient_batch']);
    return ConsumedBatch(
      ingredientName: (ingredient?['name'] ?? 'Unknown ingredient').toString(),
      qtyConsumed: _asDouble(m['qty_used']),
      unit: (ingredient?['unit_of_measure'] ?? '').toString(),
      ingBatchId: m['ing_batch_id']?.toString(),
      lotNumber: batch?['lot_number']?.toString(),
      expiryDate: _asDate(batch?['expiry_date']),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Production record under verification
// ─────────────────────────────────────────────────────────────────────────────

/// A single production_logs row as FR-03 needs to see it: the entry itself, who
/// submitted it, what it consumed, and — once actioned — who decided and why.
@immutable
class ProductionRecord {
  const ProductionRecord({
    required this.prodLogId,
    required this.batchNo,
    required this.productId,
    required this.productName,
    required this.stageName,
    required this.qtyProduced,
    required this.qtyWasted,
    required this.status,
    required this.loggedBy,
    required this.loggedByName,
    this.wastageReason,
    this.loggedAt,
    this.verifiedBy,
    this.verifiedByName,
    this.verifiedAt,
    this.rejectionReason,
    this.consumed = const <ConsumedBatch>[],
  });

  final String prodLogId;

  /// Human-readable identifier generated by FR-02, e.g. PRD-20261221-4F7Q.
  /// This is what the verifier and the FR-06 reports refer to.
  final String batchNo;

  final String productId;
  final String productName;
  final String stageName;
  final double qtyProduced;
  final double qtyWasted;

  /// Free-text note from FR-02's production form.
  final String? wastageReason;

  final VerificationStatus status;

  /// Submitting Production Supervisor (production_logs.logged_by).
  final String loggedBy;
  final String loggedByName;
  final DateTime? loggedAt;

  /// Verification Staff user who approved or rejected.
  final String? verifiedBy;
  final String? verifiedByName;
  final DateTime? verifiedAt;

  /// Mandatory on rejection (FR-03 action step 5, exception 1).
  final String? rejectionReason;

  final List<ConsumedBatch> consumed;

  bool get isPending => status == VerificationStatus.pending;

  /// What to show the user: the batch number, falling back to the row id.
  String get displayId => batchNo.isNotEmpty ? batchNo : prodLogId;

  /// Wastage as a share of the attempted output, for the detail view.
  double get wastagePercent {
    final attempted = qtyProduced + qtyWasted;
    return attempted <= 0 ? 0 : (qtyWasted / attempted) * 100;
  }

  /// True when at least one consumed line identifies its lot, so a rejection
  /// can reverse batch quantities.
  bool get hasLotDetail => consumed.any((c) => c.hasLot);

  /// [names] maps profile user_id -> full_name, fetched separately because
  /// production_logs.logged_by and .verified_by both point at profiles and a
  /// nested select cannot tell the two apart without the FK constraint names.
  factory ProductionRecord.fromMap(
      Map<String, dynamic> m, {
        Map<String, String> names = const {},
      }) {
    final product = _asMap(m['products']);
    final lines = m['production_ingredients'];
    final loggedBy = (m['logged_by'] ?? '').toString();
    final verifiedBy = m['verified_by']?.toString();

    return ProductionRecord(
      prodLogId: (m['prod_log_id'] ?? '').toString(),
      batchNo: (m['batch_no'] ?? '').toString(),
      productId: (m['product_id'] ?? '').toString(),
      productName: (product?['product_name'] ?? 'Unknown product').toString(),
      stageName: (m['stage_name'] ?? '-').toString(),
      qtyProduced: _asDouble(m['qty_produced']),
      qtyWasted: _asDouble(m['qty_wasted']),
      wastageReason: m['wastage_reason']?.toString(),
      status: statusFromDb(m['status'] as String?),
      loggedBy: loggedBy,
      loggedByName: names[loggedBy] ?? 'Unknown supervisor',
      loggedAt: _asDate(m['logged_at']),
      verifiedBy: verifiedBy,
      verifiedByName: verifiedBy == null ? null : names[verifiedBy],
      verifiedAt: _asDate(m['verified_at']),
      rejectionReason: m['rejection_reason']?.toString(),
      consumed: lines is List
          ? lines
          .whereType<Map<String, dynamic>>()
          .map(ConsumedBatch.fromMap)
          .toList()
          : const <ConsumedBatch>[],
    );
  }

  ProductionRecord copyWith({
    VerificationStatus? status,
    String? verifiedBy,
    String? verifiedByName,
    DateTime? verifiedAt,
    String? rejectionReason,
  }) {
    return ProductionRecord(
      prodLogId: prodLogId,
      batchNo: batchNo,
      productId: productId,
      productName: productName,
      stageName: stageName,
      qtyProduced: qtyProduced,
      qtyWasted: qtyWasted,
      wastageReason: wastageReason,
      status: status ?? this.status,
      loggedBy: loggedBy,
      loggedByName: loggedByName,
      loggedAt: loggedAt,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedByName: verifiedByName ?? this.verifiedByName,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      consumed: consumed,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Parsing helpers (numeric columns arrive as num or String over PostgREST)
// ─────────────────────────────────────────────────────────────────────────────

Map<String, dynamic>? _asMap(Object? v) =>
    v is Map<String, dynamic> ? v : (v is Map ? Map<String, dynamic>.from(v) : null);

double _asDouble(Object? v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

DateTime? _asDate(Object? v) => switch (v) {
  DateTime d => d,
  String s => DateTime.tryParse(s),
  _ => null,
};