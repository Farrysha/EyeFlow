// EyeFlow — FR-03 Production Verification: state and business rules.
//
// All of FR-03's decision logic lives here rather than in the widget, so it can
// be unit-tested without a device or a network (NFR-09: >= 60% coverage on
// business logic). test/verification_provider_test.dart covers AC-01, AC-02 and
// all four exception flows.

import 'package:flutter/foundation.dart';

import '../models/verification_models.dart';
import '../services/verification_repository.dart';

class VerificationProvider extends ChangeNotifier {
  VerificationProvider({
    required VerificationRepository repository,
    required this.verifierId,
    required this.isVerificationStaff,
    this.blockSelfVerification = true,
  }) : _repo = repository;

  final VerificationRepository _repo;

  /// Supabase auth user id of the signed-in verifier (supplied by FR-01).
  final String verifierId;

  /// `AuthProvider.can(Feature.verification)`, passed in rather than read here
  /// so FR-01 stays the single owner of the role table.
  final bool isVerificationStaff;

  /// Segregation of duties: a user may not action an entry they submitted.
  /// Not stated in the SRS — see ambiguity A14 in the design note.
  final bool blockSelfVerification;

  // ── Messages. Wording is taken verbatim from FR-03 (Table 3.5). ────────────
  static const msgReasonRequired = 'Please provide a reason for rejection.';
  static const msgAlreadyActioned =
      'This record has already been verified. Refreshing the list.';
  static const msgAccessDenied =
      'Access denied. You do not have permission to verify production records.';
  static const msgNetwork =
      'Unable to submit your decision. Please try again when the connection returns.';
  static const msgLoadFailed =
      'Unable to load production records. Please try again when the connection returns.';
  static const msgSelfVerification =
      'You cannot verify a production record that you submitted.';

  // ── State ─────────────────────────────────────────────────────────────────
  final Map<VerificationStatus, List<ProductionRecord>> _byStatus = {};

  VerificationStatus _tab = VerificationStatus.pending;
  bool _loading = false;
  String _query = '';
  String? _busyId;
  String? error;
  String? info;

  VerificationStatus get tab => _tab;
  bool get loading => _loading;
  String get query => _query;

  /// Id of the record currently being approved or rejected, so the UI can
  /// disable its buttons and avoid a double submission.
  String? get busyId => _busyId;

  List<ProductionRecord> get records =>
      List.unmodifiable(_byStatus[_tab] ?? const <ProductionRecord>[]);

  /// Records for the active tab after the free-text filter is applied.
  List<ProductionRecord> get visibleRecords {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return records;
    return records
        .where(
          (r) =>
      r.productName.toLowerCase().contains(q) ||
          r.batchNo.toLowerCase().contains(q) ||
          r.prodLogId.toLowerCase().contains(q) ||
          r.stageName.toLowerCase().contains(q) ||
          r.loggedByName.toLowerCase().contains(q),
    )
        .toList(growable: false);
  }

  int countOf(VerificationStatus s) => _byStatus[s]?.length ?? 0;

  /// True once the active tab has been fetched at least once, so the UI can
  /// tell "nothing yet" from "nothing matches".
  bool get hasLoaded => _byStatus.containsKey(_tab);

  // ── Loading ───────────────────────────────────────────────────────────────

  /// FR-03 pre-condition and exception 3: a non-verifier never sees the queue.
  Future<void> load({bool force = false}) async {
    if (!isVerificationStaff) {
      error = msgAccessDenied;
      notifyListeners();
      return;
    }
    if (_loading) return;
    if (!force && _byStatus.containsKey(_tab)) return;

    _loading = true;
    error = null;
    notifyListeners();
    try {
      // FR-03 action step 1: most recent first (ordered by the repository).
      _byStatus[_tab] = await _repo.fetchByStatus(_tab);
    } catch (_) {
      error = msgLoadFailed;
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() => load(force: true);

  Future<void> setTab(VerificationStatus s) async {
    if (_tab == s) return;
    _tab = s;
    error = null;
    info = null;
    notifyListeners();
    await load();
  }

  void setQuery(String q) {
    _query = q;
    notifyListeners();
  }

  void clearMessages() {
    error = null;
    info = null;
    notifyListeners();
  }

  // ── Validation ────────────────────────────────────────────────────────────

  /// FR-03 exception 1. Returns null when the reason is acceptable.
  static String? validateReason(String reason) =>
      reason.trim().isEmpty ? msgReasonRequired : null;

  // ── Decisions (UC-04.1 / UC-04.2) ─────────────────────────────────────────

  /// FR-03 action step 4: approve a pending record.
  Future<bool> approve(ProductionRecord record) {
    return _decide(
      record,
          () => _repo.approve(prodLogId: record.prodLogId, verifierId: verifierId),
      'Record ${record.displayId} verified. Inventory movements committed.',
    );
  }

  /// FR-03 action step 5: reject a pending record with a mandatory reason.
  Future<bool> reject(ProductionRecord record, String reason) async {
    final problem = validateReason(reason);
    if (problem != null) {
      error = problem;
      notifyListeners();
      return false;
    }
    return _decide(
      record,
          () => _repo.reject(
        prodLogId: record.prodLogId,
        verifierId: verifierId,
        reason: reason.trim(),
      ),
      'Record ${record.displayId} rejected and returned to '
          '${record.loggedByName} for correction.',
    );
  }

  Future<bool> _decide(
      ProductionRecord record,
      Future<DecisionOutcome> Function() action,
      String successMessage,
      ) async {
    error = null;
    info = null;

    if (!isVerificationStaff) {
      error = msgAccessDenied;
      notifyListeners();
      return false;
    }
    if (blockSelfVerification && record.loggedBy == verifierId) {
      error = msgSelfVerification;
      notifyListeners();
      return false;
    }
    // Guards against acting on a record the list has not refreshed yet.
    if (!record.isPending) {
      await refresh();
      error = msgAlreadyActioned;
      notifyListeners();
      return false;
    }
    if (_busyId != null) return false;

    _busyId = record.prodLogId;
    notifyListeners();

    final outcome = await action();

    _busyId = null;

    switch (outcome) {
      case DecisionOutcome.ok:
      // The record leaves Pending and joins another tab, so every cached
      // list is now stale. Reload first: load() clears `error`, so the
      // message has to be set after it, not before.
        _byStatus.clear();
        await load(force: true);
        info = successMessage;
        notifyListeners();
        return true;
      case DecisionOutcome.alreadyActioned:
        _byStatus.clear();
        await load(force: true);
        error = msgAlreadyActioned;
        notifyListeners();
        return false;
      case DecisionOutcome.unauthorised:
        error = msgAccessDenied;
        notifyListeners();
        return false;
      case DecisionOutcome.networkError:
      // FR-03 exception 4: the record stays Pending, nothing is queued.
        error = msgNetwork;
        notifyListeners();
        return false;
    }
  }
}