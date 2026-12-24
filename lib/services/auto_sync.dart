// FR-07: sends queued records on reconnect, app resume and every 30 s.
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/production_repository.dart';
import 'offline_inventory_store.dart';

class AutoSync with WidgetsBindingObserver {
  void start() {
    WidgetsBinding.instance.addObserver(this);
    Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) sync();
    });
    Timer.periodic(const Duration(seconds: 30), (_) => sync());
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync();
  }

  Future<void> sync() async {
    if (Supabase.instance.client.auth.currentUser == null) return;
    try {
      await ProductionRepository().syncQueue();
      await OfflineInventoryStore().sync();
    } catch (e) {
      debugPrint('Auto sync failed, will retry: $e');
    }
  }
}
