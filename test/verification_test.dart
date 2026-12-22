// EyeFlow — FR-03 Production Verification: unit tests.
//
// Covers AC-01 and AC-02 from Table 3.5 plus all four exception flows, with no
// device and no network (NFR-09: >= 60% coverage on business logic).
//
// Run with:  flutter test test/verification_provider_test.dart

import 'package:eyeflow/models/verification_models.dart';
import 'package:eyeflow/providers/verification_provider.dart';
import 'package:eyeflow/services/verification_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const _verifierId = 'VER-01';
const _supervisorId = 'SUP-01';

ProductionRecord _record({
  String id = 'PL-0001',
  String batchNo = 'PRD-20261221-AAAA',
  VerificationStatus status = VerificationStatus.pending,
  String loggedBy = _supervisorId,
  int minutesAgo = 10,
  bool withLot = true,
}) {
  return ProductionRecord(
    prodLogId: id,
    batchNo: batchNo,
    productId: 'P-001',
    productName: 'Cheese Puffs',
    stageName: 'Baking',
    qtyProduced: 100,
    qtyWasted: 4,
    wastageReason: 'Trimmed edges',
    status: status,
    loggedBy: loggedBy,
    loggedByName: 'Amirul Asyraf',
    loggedAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
    consumed: [
      ConsumedBatch(
        ingredientName: 'Wheat Flour',
        qtyConsumed: 12.5,
        unit: 'kg',
        ingBatchId: withLot ? 'IB-1' : null,
        lotNumber: withLot ? 'LOT-1' : null,
      ),
    ],
  );
}

/// Every decision fails as if the connection had dropped (FR-03 exception 4).
class _OfflineRepository implements VerificationRepository {
  _OfflineRepository(this._inner);

  final InMemoryVerificationRepository _inner;

  @override
  Future<List<ProductionRecord>> fetchByStatus(
      VerificationStatus status, {
        int limit = 50,
      }) => _inner.fetchByStatus(status, limit: limit);

  @override
  Future<ProductionRecord> fetchDetail(String prodLogId) =>
      _inner.fetchDetail(prodLogId);

  @override
  Future<DecisionOutcome> approve({
    required String prodLogId,
    required String verifierId,
  }) async => DecisionOutcome.networkError;

  @override
  Future<DecisionOutcome> reject({
    required String prodLogId,
    required String verifierId,
    required String reason,
  }) async => DecisionOutcome.networkError;
}

VerificationProvider _provider(
    VerificationRepository repo, {
      bool isVerificationStaff = true,
    }) {
  return VerificationProvider(
    repository: repo,
    verifierId: _verifierId,
    isVerificationStaff: isVerificationStaff,
  );
}

void main() {
  group('FR-03 AC-01 — approve a pending record', () {
    test('sets Verified, records the verifier and leaves the pending queue',
            () async {
          final repo = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(repo);
          await vp.load();

          expect(vp.records.length, 1);

          final ok = await vp.approve(vp.records.first);

          expect(ok, isTrue);
          expect(vp.records, isEmpty, reason: 'no longer Pending');
          expect(vp.error, isNull);
          expect(vp.info, contains('PRD-20261221-AAAA'));
          expect(vp.info, contains('verified'));

          final stored = repo.all.single;
          expect(stored.status, VerificationStatus.verified);
          expect(stored.verifiedBy, _verifierId);
          expect(stored.verifiedAt, isNotNull);
        });

    test('the approved record appears on the Verified tab', () async {
      final repo = InMemoryVerificationRepository(seed: [_record()]);
      final vp = _provider(repo);
      await vp.load();
      await vp.approve(vp.records.first);

      await vp.setTab(VerificationStatus.verified);

      expect(vp.records.single.prodLogId, 'PL-0001');
    });
  });

  group('FR-03 AC-02 — reject with a reason', () {
    test('sets Rejected and stores the reason against the record', () async {
      final repo = InMemoryVerificationRepository(seed: [_record()]);
      final vp = _provider(repo);
      await vp.load();

      final ok = await vp.reject(vp.records.first, '  Wastage looks wrong  ');

      expect(ok, isTrue);
      final stored = repo.all.single;
      expect(stored.status, VerificationStatus.rejected);
      expect(stored.rejectionReason, 'Wastage looks wrong',
          reason: 'trimmed before storing');
      expect(stored.verifiedBy, _verifierId);
      expect(stored.verifiedAt, isNotNull);
    });

    test('the rejected record is returned to the supervisor with the reason',
            () async {
          final repo = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(repo);
          await vp.load();
          await vp.reject(vp.records.first, 'Recount the output');

          await vp.setTab(VerificationStatus.rejected);

          expect(vp.records.single.rejectionReason, 'Recount the output');
          expect(vp.records.single.loggedBy, _supervisorId);
        });
  });

  group('FR-03 exception flows', () {
    test('1 — rejection without a reason is refused and nothing changes',
            () async {
          final repo = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(repo);
          await vp.load();

          final ok = await vp.reject(vp.records.first, '   ');

          expect(ok, isFalse);
          expect(vp.error, VerificationProvider.msgReasonRequired);
          expect(repo.all.single.status, VerificationStatus.pending);
        });

    test('2 — a record actioned by another verifier is refused and refreshed',
            () async {
          final repo = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(repo);
          await vp.load();
          final stale = vp.records.first;

          // Another verifier approves it while this queue is still showing it.
          await repo.approve(prodLogId: stale.prodLogId, verifierId: 'VER-02');

          final ok = await vp.approve(stale);

          expect(ok, isFalse);
          expect(vp.error, VerificationProvider.msgAlreadyActioned);
          expect(vp.records, isEmpty, reason: 'list refreshed');
          expect(repo.all.single.verifiedBy, 'VER-02', reason: 'not overwritten');
        });

    test('3 — a non-verification role sees no queue and cannot decide',
            () async {
          final repo = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(repo, isVerificationStaff: false);

          await vp.load();
          expect(vp.error, VerificationProvider.msgAccessDenied);
          expect(vp.records, isEmpty);

          final ok = await vp.approve(_record());
          expect(ok, isFalse);
          expect(vp.error, VerificationProvider.msgAccessDenied);
          expect(repo.all.single.status, VerificationStatus.pending);
        });

    test('4 — a network failure leaves the record Pending, nothing is queued',
            () async {
          final inner = InMemoryVerificationRepository(seed: [_record()]);
          final vp = _provider(_OfflineRepository(inner));
          await vp.load();

          final ok = await vp.approve(vp.records.first);

          expect(ok, isFalse);
          expect(vp.error, VerificationProvider.msgNetwork);
          expect(inner.all.single.status, VerificationStatus.pending);
          expect(vp.busyId, isNull, reason: 'buttons re-enabled after failure');
        });
  });

  group('Queue behaviour', () {
    test('pending records are listed most recent first', () async {
      final repo = InMemoryVerificationRepository(
        seed: [
          _record(id: 'OLD', minutesAgo: 600),
          _record(id: 'NEW', minutesAgo: 5),
          _record(id: 'MID', minutesAgo: 120),
        ],
      );
      final vp = _provider(repo);
      await vp.load();

      expect(vp.records.map((r) => r.prodLogId), ['NEW', 'MID', 'OLD']);
    });

    test('only Pending records are offered for decision', () async {
      final repo = InMemoryVerificationRepository(
        seed: [
          _record(id: 'A'),
          _record(id: 'B', status: VerificationStatus.verified),
          _record(id: 'C', status: VerificationStatus.rejected),
        ],
      );
      final vp = _provider(repo);
      await vp.load();

      expect(vp.records.map((r) => r.prodLogId), ['A']);
    });

    test('search filters the active tab by product, record id or supervisor',
            () async {
          final repo = InMemoryVerificationRepository(
            seed: [
              _record(id: 'PL-0001', batchNo: 'PRD-20261221-AAAA'),
              _record(id: 'PL-0002', batchNo: 'PRD-20261221-BBBB'),
            ],
          );
          final vp = _provider(repo);
          await vp.load();

          vp.setQuery('pl-0002');
          expect(vp.visibleRecords.single.prodLogId, 'PL-0002');

          vp.setQuery('prd-20261221-bbbb');
          expect(vp.visibleRecords.single.prodLogId, 'PL-0002',
              reason: 'searchable by FR-02 batch number');

          vp.setQuery('amirul');
          expect(vp.visibleRecords.length, 2);

          vp.setQuery('nothing here');
          expect(vp.visibleRecords, isEmpty);
        });

    test('a verifier cannot action a record they submitted themselves',
            () async {
          final repo = InMemoryVerificationRepository(
            seed: [_record(loggedBy: _verifierId)],
          );
          final vp = _provider(repo);
          await vp.load();

          final ok = await vp.approve(vp.records.first);

          expect(ok, isFalse);
          expect(vp.error, VerificationProvider.msgSelfVerification);
          expect(repo.all.single.status, VerificationStatus.pending);
        });
  });

  group('Validation and formatting helpers', () {
    test('validateReason requires non-blank text', () {
      expect(VerificationProvider.validateReason(''),
          VerificationProvider.msgReasonRequired);
      expect(VerificationProvider.validateReason('   '),
          VerificationProvider.msgReasonRequired);
      expect(VerificationProvider.validateReason('Recount'), isNull);
    });

    test('status values survive a round trip through the database form', () {
      for (final s in VerificationStatus.values) {
        expect(statusFromDb(statusToDb(s)), s);
      }
      expect(statusFromDb('VERIFIED'), VerificationStatus.verified);
      expect(statusFromDb(null), VerificationStatus.pending,
          reason: 'unknown values stay in the queue rather than vanish');
    });

    test('wastage percentage is a share of the attempted output', () {
      final r = _record();
      expect(r.wastagePercent, closeTo(4 / 104 * 100, 0.001));
    });

    test('a record parses from the live production_logs row shape', () {
      final r = ProductionRecord.fromMap({
        'prod_log_id': '99999999-9999-4999-8999-999999999999',
        'batch_no': 'PRD-20261221-9K2M',
        'product_id': 'P-9',
        'stage_name': 'Mixing',
        'qty_produced': 250,
        'qty_wasted': 10,
        'wastage_reason': 'Mixer overflow',
        'status': 'Pending',
        'logged_by': 'SUP-09',
        'logged_at': '2026-12-20T08:30:00Z',
        'products': {'product_name': 'Corn Curls'},
        'production_ingredients': [
          {
            'qty_used': 7,
            'ing_batch_id': 'IB-9',
            'ingredients': {'name': 'Corn Grits', 'unit_of_measure': 'kg'},
            'ingredient_batch': {
              'lot_number': 'LOT-9',
              'expiry_date': '2027-01-01',
            },
          },
          {
            'qty_used': '2.5',
            'ing_batch_id': null,
            'ingredients': {'name': 'Salt', 'unit_of_measure': 'kg'},
            'ingredient_batch': null,
          },
        ],
      }, names: {'SUP-09': 'Daniel'});

      expect(r.productName, 'Corn Curls');
      expect(r.displayId, 'PRD-20261221-9K2M');
      expect(r.qtyProduced, 250);
      expect(r.wastageReason, 'Mixer overflow');
      expect(r.loggedByName, 'Daniel');
      expect(r.status, VerificationStatus.pending);

      expect(r.consumed.length, 2);
      expect(r.consumed.first.ingredientName, 'Corn Grits');
      expect(r.consumed.first.qtyConsumed, 7);
      expect(r.consumed.first.lotNumber, 'LOT-9');
      expect(r.consumed.first.hasLot, isTrue);

      expect(r.consumed.last.qtyConsumed, 2.5, reason: 'numeric sent as text');
      expect(r.consumed.last.hasLot, isFalse,
          reason: 'FR-02 has not recorded the lot for this line');
      expect(r.hasLotDetail, isTrue, reason: 'at least one line has a lot');
    });

    test('displayId falls back to the row id when FR-02 sent no batch number',
            () {
          expect(_record(batchNo: '').displayId, 'PL-0001');
        });

    test('a record with no lots at all cannot drive a per-batch reversal', () {
      final r = _record(withLot: false);
      expect(r.hasLotDetail, isFalse);
      expect(r.consumed.single.ingredientName, 'Wheat Flour');
    });

  });
}