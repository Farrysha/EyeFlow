import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../database/offline_database.dart';

class SyncOperation {
  const SyncOperation({
    required this.id,
    required this.userId,
    required this.type,
    required this.entityType,
    required this.entityId,
    required this.payload,
    required this.retryCount,
  });

  final String id;
  final String userId;
  final String type;
  final String entityType;
  final String entityId;
  final Map<String, dynamic> payload;
  final int retryCount;

  factory SyncOperation.fromRow(Map<String, Object?> row) => SyncOperation(
    id: row['operation_id']! as String,
    userId: row['user_id']! as String,
    type: row['operation_type']! as String,
    entityType: row['entity_type']! as String,
    entityId: row['entity_id']! as String,
    payload: (jsonDecode(row['payload']! as String) as Map)
        .cast<String, dynamic>(),
    retryCount: row['retry_count'] as int? ?? 0,
  );
}

class SyncConflictException implements Exception {
  const SyncConflictException(this.code, this.message, {this.serverPayload});
  final String code;
  final String message;
  final Map<String, dynamic>? serverPayload;
}

class SyncPermanentException implements Exception {
  const SyncPermanentException(this.code, this.message);
  final String code;
  final String message;
}

typedef SyncOperationHandler = Future<void> Function(SyncOperation operation);

/// Shared outbox runner. Feature repositories register handlers for their
/// operation types; all retries and status transitions remain centralized.
class SyncService extends ChangeNotifier {
  SyncService({OfflineDatabase? database, Connectivity? connectivity})
    : _database = database ?? OfflineDatabase.instance,
      _connectivity = connectivity ?? Connectivity();

  final OfflineDatabase _database;
  final Connectivity _connectivity;
  final Map<String, SyncOperationHandler> _handlers = {};
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _retryTimer;
  bool _started = false;
  bool _syncing = false;
  bool _online = false;
  String? _lastError;
  int _pending = 0;

  bool get isOnline => _online;
  bool get isSyncing => _syncing;
  int get pendingCount => _pending;
  String? get lastError => _lastError;

  void registerHandler(String operationType, SyncOperationHandler handler) {
    _handlers[operationType] = handler;
  }

  void unregisterHandler(String operationType) {
    _handlers.remove(operationType);
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await _database.initialize();
    await _database.recoverInterruptedOperations();
    await refreshPendingCount();
    final current = await _connectivity.checkConnectivity();
    _online = _hasNetwork(current);
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final wasOnline = _online;
      _online = _hasNetwork(results);
      notifyListeners();
      if (!wasOnline && _online) unawaited(synchronize());
    });
    notifyListeners();
    if (_online) unawaited(synchronize());
  }

  bool _hasNetwork(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  Future<void> refreshPendingCount() async {
    _pending = await _database.pendingCount();
    notifyListeners();
  }

  Future<void> synchronize() async {
    if (_syncing) return;
    final connectivity = await _connectivity.checkConnectivity();
    _online = _hasNetwork(connectivity);
    if (!_online) {
      await refreshPendingCount();
      return;
    }

    _syncing = true;
    _lastError = null;
    notifyListeners();
    try {
      while (_online) {
        final rows = await _database.dueOperations();
        if (rows.isEmpty) break;
        var madeProgress = false;
        for (final row in rows) {
          final operation = SyncOperation.fromRow(row);
          final handler = _handlers[operation.type];
          if (handler == null) {
            // Keep unknown operations pending. A later app version may
            // register the handler; do not discard business data.
            continue;
          }
          await _database.updateOperation(operation.id, status: 'syncing');
          try {
            await handler(operation);
            await _database.markSynced(operation.id);
            madeProgress = true;
          } on SyncConflictException catch (e) {
            await _database.markConflict(
              operationId: operation.id,
              code: e.code,
              message: e.message,
              serverPayload: e.serverPayload,
            );
            madeProgress = true;
          } on SyncPermanentException catch (e) {
            await _database.markConflict(
              operationId: operation.id,
              code: e.code,
              message: e.message,
            );
            madeProgress = true;
          } catch (e) {
            final retries = operation.retryCount + 1;
            final delay = _retryDelay(retries);
            await _database.updateOperation(
              operation.id,
              status: 'retrying',
              retryCount: retries,
              nextAttemptAt: DateTime.now().toUtc().add(delay),
              lastError: e.toString(),
            );
            _lastError = e.toString();
            _retryTimer?.cancel();
            _retryTimer = Timer(delay, () => unawaited(synchronize()));
            // A transport failure generally means the connection is gone.
            // Stop this pass; connectivity events or a later foreground pass
            // will resume it.
            madeProgress = false;
            break;
          }
        }
        if (!madeProgress) break;
      }
    } finally {
      _syncing = false;
      await refreshPendingCount();
      notifyListeners();
    }
  }

  Duration _retryDelay(int attempt) {
    final exponent = min(attempt - 1, 8);
    final seconds = min(30 * 60, 5 * pow(2, exponent).toInt());
    final jitter = Random().nextInt(5);
    return Duration(seconds: seconds + jitter);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }
}
