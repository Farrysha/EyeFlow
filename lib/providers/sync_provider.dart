import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/sync/sync_service.dart';

/// UI-facing synchronization state. Feature repositories enqueue operations;
/// this provider exposes connection and queue status to the application shell.
class SyncProvider extends ChangeNotifier with WidgetsBindingObserver {
  SyncProvider(this.service) {
    WidgetsBinding.instance.addObserver(this);
    service.addListener(_relay);
    unawaited(service.start());
  }

  final SyncService service;

  bool get isOnline => service.isOnline;
  bool get isSyncing => service.isSyncing;
  int get pendingCount => service.pendingCount;
  String? get lastError => service.lastError;

  void _relay() => notifyListeners();

  Future<void> syncNow() => service.synchronize();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      service.synchronize();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    service.removeListener(_relay);
    service.dispose();
    super.dispose();
  }
}
