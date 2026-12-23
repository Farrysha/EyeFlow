# EyeFlow Offline Synchronization — Implementation Status

## Current milestone: local persistence and synchronization foundation

This change introduces the native SQLite/outbox foundation while preserving the
existing Provider and Supabase architecture.

### Added

- `lib/database/offline_database.dart`
  - Native SQLite database initialization.
  - FFI initialization for Windows and Linux.
  - JSON cache storage.
  - Persistent `sync_operations` outbox.
  - Conflict records and metadata storage.
  - Recovery of operations left in `syncing` after an app crash.
- `lib/services/sync/sync_service.dart`
  - Connectivity monitoring.
  - Handler registration by operation type.
  - Ordered outbox execution.
  - Idempotency key preservation (`operation_id`).
  - Retry with exponential backoff and jitter.
  - Explicit conflict/permanent-failure handling.
- `lib/providers/sync_provider.dart`
  - Provider-facing online, syncing, pending-count and error state.
- `main.dart`
  - Initializes the local database before application providers.
  - Registers `SyncProvider` without replacing `AuthProvider`.
- `pubspec.yaml`
  - Adds SQLite, desktop FFI, connectivity and path dependencies.

## Important: this is not yet full offline operation

The existing feature repositories still need to be migrated to this foundation.

1. `ProductionRepository` still uses `SharedPreferences` for its existing
   production queue and master-data cache. Migrate the queue to
   `sync_operations`, including one-time import of `production_queue_v1`.
2. `SupabaseInventoryStore` still writes directly to Supabase. Add a local
   inventory repository and operation handlers for receive, edit, delete and
   stock movement. Do not synchronize absolute stock balances as blind
   overwrites.
3. `BomProvider` still reads and writes directly to Supabase. Cache reads and
   queue recipe changes with version checks.
4. `SupabaseVerificationRepository` still requires a live RPC for decisions.
   Offline decisions should be queued as *pending requests* and must not be
   displayed as verified/rejected until the server confirms them.
5. Invoice image files need durable app-private file storage and a separate
   upload queue. AI scanning remains deferred until connectivity returns.
6. Add secure cached profile/session policy for offline startup. Never store
   passwords or service-role credentials in SQLite.
7. Add Supabase SQL migrations for idempotent operation receipts and atomic
   stock movement RPCs before enabling multi-device inventory synchronization.

## Platform scope

The database initialization targets native Flutter platforms. Android/iOS/macOS
use sqflite's platform implementation; Windows/Linux use `sqflite_common_ffi`.
This native implementation is not intended for Flutter Web.

## Before running

Run `flutter pub get`, then `dart run build_runner build` only if future code
introduces generated sources. No generated database code is required by this
SQLite implementation.

Run the existing test suite and native builds on each target platform. The
editing environment used to prepare this milestone did not have Flutter/Dart
installed, so compilation and device tests could not be executed here.
