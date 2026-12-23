import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

/// Features gated by role (FR-01 AC-02, BR-07).
enum Feature {
  production,
  verification,
  inventory,
  batchTracking,
  reports,
  bom,
  aiAssistant,
  aiScan,
}

const _access = <UserRole, Set<Feature>>{
  UserRole.productionSupervisor: {
    Feature.production,
    Feature.inventory,
    Feature.aiScan,
    Feature.batchTracking,
    Feature.reports,
    Feature.aiAssistant,
  },
  UserRole.verificationStaff: {Feature.verification},
  UserRole.inventoryStaff: {
    Feature.inventory,
    Feature.aiScan,
    Feature.batchTracking,
  },
  UserRole.management: {
    Feature.production ,
    Feature.verification ,
    Feature.inventory ,
    Feature.aiScan ,
    Feature.reports,
    Feature.bom,
    Feature.batchTracking,
    Feature.aiAssistant,
  },
};

class AuthProvider extends ChangeNotifier {
  final _client = Supabase.instance.client;
  AppUser? user;
  bool loading = false;
  String? error;

  bool get isLoggedIn => user != null;
  bool can(Feature f) =>
      user != null && (_access[user!.role]?.contains(f) ?? false);

  /// Restores an existing session on app start (token is stored securely by supabase_flutter).
  Future<void> restoreSession() async {
    if (_client.auth.currentSession == null) return;
    try {
      await _loadProfile();
    } catch (_) {
      /* stay logged out; offline restore handled in FR-07 */
    }
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    error = null;
    if (email.trim().isEmpty || password.isEmpty) {
      error = 'Please enter your email/username and password.';
      notifyListeners();
      return false;
    }
    loading = true;
    notifyListeners();
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _loadProfile();
      return true;
    } on AuthException catch (e) {
      error = e.message.toLowerCase().contains('invalid')
          ? 'Invalid email or password. Please try again.'
          : 'Account not found. Please check your login details or contact the administrator.';
    } on StateError {
      await _client.auth.signOut();
      error = 'Account not found. Please check your login details or contact the administrator.';
    } catch (_) {
      error = 'Unable to connect to server. Please check your internet connection and try again.';
    } finally {
      loading = false;
      notifyListeners();
    }
    return false;
  }

  Future<void> _loadProfile() async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', _client.auth.currentUser!.id)
        .maybeSingle();
    if (row == null) throw StateError('no profile');
    user = AppUser.fromMap(row);
  }

  Future<void> logout() async {
    await _client.auth.signOut();
    user = null;
    notifyListeners();
  }
}
