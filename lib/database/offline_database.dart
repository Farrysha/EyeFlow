import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'database_factory_stub.dart'
    if (dart.library.ffi) 'database_factory_ffi.dart' as database_factory;

/// Persistent native database used by EyeFlow's offline-first repositories.
///
/// SQLite is the local working copy. Supabase remains the authoritative source
/// for shared business state. Every local business write and its outbox entry
/// must be committed in the same [transaction].
class OfflineDatabase {
  OfflineDatabase._();

  static final OfflineDatabase instance = OfflineDatabase._();
  static const _databaseName = 'eyeflow_offline.db';
  static const _databaseVersion = 1;

  Database? _database;

  Future<void> initialize() async {
    if (_database != null) return;

    // sqflite uses its native plugin on Android/iOS/macOS. Windows and Linux
    // use the FFI implementation.
    if (!kIsWeb) database_factory.configureDesktopDatabaseFactory();

    final directory = await getApplicationSupportDirectory();
    final dbPath = p.join(directory.path, _databaseName);
    _database = await openDatabase(
      dbPath,
      version: _databaseVersion,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Add forward-only migrations here. Never delete pending outbox rows
        // as part of an ordinary schema upgrade.
        if (oldVersion < 1) await _createSchema(db);
      },
    );
  }

  Future<Database> get db async {
    await initialize();
    return _database!;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE cache_entries (
        cache_key TEXT PRIMARY KEY,
        payload TEXT NOT NULL,
        fetched_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE local_records (
        user_id TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        payload TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        PRIMARY KEY(user_id, entity_type, entity_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_operations (
        operation_id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        operation_type TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        payload TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        retry_count INTEGER NOT NULL DEFAULT 0,
        next_attempt_at TEXT,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX sync_operations_due_idx
      ON sync_operations(status, next_attempt_at, created_at)
    ''');
    await db.execute('''
      CREATE INDEX sync_operations_user_idx
      ON sync_operations(user_id, status, created_at)
    ''');
    await db.execute('''
      CREATE TABLE sync_conflicts (
        operation_id TEXT PRIMARY KEY,
        conflict_code TEXT NOT NULL,
        conflict_message TEXT NOT NULL,
        server_payload TEXT,
        detected_at TEXT NOT NULL,
        FOREIGN KEY(operation_id) REFERENCES sync_operations(operation_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE local_metadata (
        metadata_key TEXT PRIMARY KEY,
        metadata_value TEXT NOT NULL
      )
    ''');
  }

  /// Cache a JSON-compatible server response for offline reads.
  Future<void> putCache(String key, Object payload) async {
    final database = await db;
    await database.insert(
      'cache_entries',
      {
        'cache_key': key,
        'payload': jsonEncode(payload),
        'fetched_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<T?> getCache<T>(String key) async {
    final database = await db;
    final rows = await database.query(
      'cache_entries',
      columns: ['payload'],
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.single['payload']! as String) as T;
  }

  /// Atomically writes a local business change and its corresponding outbox
  /// operation. Callers should put both writes in this transaction.
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) async {
    final database = await db;
    return database.transaction(action);
  }

  Future<void> enqueue({
    required String operationId,
    required String userId,
    required String operationType,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {
    final database = await db;
    await database.transaction((txn) => enqueueInTransaction(
      txn,
      operationId: operationId,
      userId: userId,
      operationType: operationType,
      entityType: entityType,
      entityId: entityId,
      payload: payload,
    ));
  }

  /// Insert an outbox row inside a caller-owned SQLite transaction. This is
  /// the required API for feature repositories: local record + outbox row
  /// must commit or roll back together.
  Future<void> enqueueInTransaction(
    Transaction txn, {
    required String operationId,
    required String userId,
    required String operationType,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await txn.insert(
      'sync_operations',
      {
        'operation_id': operationId,
        'user_id': userId,
        'operation_type': operationType,
        'entity_type': entityType,
        'entity_id': entityId,
        'payload': jsonEncode(payload),
        'status': 'pending',
        'retry_count': 0,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Save/replace one local entity and enqueue its server operation atomically.
  Future<void> saveLocalRecordAndEnqueue({
    required String userId,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> record,
    required String operationId,
    required String operationType,
    required Map<String, dynamic> operationPayload,
    bool isDeleted = false,
  }) async {
    final database = await db;
    final now = DateTime.now().toUtc().toIso8601String();
    await database.transaction((txn) async {
      await txn.insert(
        'local_records',
        {
          'user_id': userId,
          'entity_type': entityType,
          'entity_id': entityId,
          'payload': jsonEncode(record),
          'is_deleted': isDeleted ? 1 : 0,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await enqueueInTransaction(
        txn,
        operationId: operationId,
        userId: userId,
        operationType: operationType,
        entityType: entityType,
        entityId: entityId,
        payload: operationPayload,
      );
    });
  }

  Future<List<Map<String, dynamic>>> readLocalRecords({
    required String userId,
    required String entityType,
    bool includeDeleted = false,
  }) async {
    final database = await db;
    final rows = await database.query(
      'local_records',
      where: includeDeleted
          ? 'user_id = ? AND entity_type = ?'
          : 'user_id = ? AND entity_type = ? AND is_deleted = 0',
      whereArgs: [userId, entityType],
      orderBy: 'updated_at DESC',
    );
    return [
      for (final row in rows)
        (jsonDecode(row['payload']! as String) as Map).cast<String, dynamic>(),
    ];
  }

  Future<List<Map<String, Object?>>> dueOperations({int limit = 50}) async {
    final database = await db;
    final now = DateTime.now().toUtc().toIso8601String();
    return database.query(
      'sync_operations',
      where: "status IN ('pending', 'retrying') AND "
          '(next_attempt_at IS NULL OR next_attempt_at <= ?)',
      whereArgs: [now],
      orderBy: 'created_at ASC',
      limit: limit,
    );
  }

  Future<void> updateOperation(
    String operationId, {
    required String status,
    int? retryCount,
    DateTime? nextAttemptAt,
    String? lastError,
  }) async {
    final database = await db;
    final values = <String, Object?>{
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'last_error': lastError,
      'next_attempt_at': nextAttemptAt?.toUtc().toIso8601String(),
    };
    if (retryCount != null) values['retry_count'] = retryCount;
    await database.update(
      'sync_operations',
      values,
      where: 'operation_id = ?',
      whereArgs: [operationId],
    );
  }

  Future<void> markSynced(String operationId) async {
    final database = await db;
    await database.delete(
      'sync_conflicts',
      where: 'operation_id = ?',
      whereArgs: [operationId],
    );
    await database.delete(
      'sync_operations',
      where: 'operation_id = ?',
      whereArgs: [operationId],
    );
  }

  Future<void> markConflict({
    required String operationId,
    required String code,
    required String message,
    Map<String, dynamic>? serverPayload,
  }) async {
    final database = await db;
    final now = DateTime.now().toUtc().toIso8601String();
    await database.transaction((txn) async {
      await txn.update(
        'sync_operations',
        {'status': 'conflict', 'last_error': message, 'updated_at': now},
        where: 'operation_id = ?',
        whereArgs: [operationId],
      );
      await txn.insert(
        'sync_conflicts',
        {
          'operation_id': operationId,
          'conflict_code': code,
          'conflict_message': message,
          'server_payload': serverPayload == null
              ? null
              : jsonEncode(serverPayload),
          'detected_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<int> pendingCount({String? userId}) async {
    final database = await db;
    final result = await database.rawQuery(
      userId == null
          ? "SELECT COUNT(*) AS count FROM sync_operations WHERE status != 'synced'"
          : "SELECT COUNT(*) AS count FROM sync_operations "
                "WHERE status != 'synced' AND user_id = ?",
      userId == null ? null : [userId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<Map<String, Object?>>> conflicts({String? userId}) async {
    final database = await db;
    return database.rawQuery(
      userId == null
          ? '''SELECT o.*, c.conflict_code, c.conflict_message,
                     c.server_payload, c.detected_at
              FROM sync_operations o JOIN sync_conflicts c
              ON c.operation_id = o.operation_id
              ORDER BY c.detected_at DESC'''
          : '''SELECT o.*, c.conflict_code, c.conflict_message,
                     c.server_payload, c.detected_at
              FROM sync_operations o JOIN sync_conflicts c
              ON c.operation_id = o.operation_id
              WHERE o.user_id = ? ORDER BY c.detected_at DESC''',
      userId == null ? null : [userId],
    );
  }

  Future<void> recoverInterruptedOperations() async {
    final database = await db;
    await database.update(
      'sync_operations',
      {
        'status': 'pending',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: "status = 'syncing'",
    );
  }

  Future<void> setMetadata(String key, String value) async {
    final database = await db;
    await database.insert(
      'local_metadata',
      {'metadata_key': key, 'metadata_value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getMetadata(String key) async {
    final database = await db;
    final rows = await database.query(
      'local_metadata',
      columns: ['metadata_value'],
      where: 'metadata_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single['metadata_value'] as String;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
