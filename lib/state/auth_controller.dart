import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../data/device_services.dart';
import '../data/local_store.dart';
import '../data/staff_repository.dart';
import 'safe_notify.dart';

class AuthController extends ChangeNotifier with SafeNotify {
  AuthController({
    required this.api,
    required this.repo,
    required this.store,
    required this.biometrics,
  });

  final ApiClient api;
  final StaffRepository repo;
  final LocalStore store;
  final BiometricService biometrics;

  bool ready = false;
  String? token;
  String name = '';
  String email = '';
  bool locked = false;

  bool get signedIn => token != null;
  bool get biometricEnabled => store.getBool(LocalStore.kBio);

  Future<void> init() async {
    final saved = store.getString(LocalStore.kServer);
    if (saved != null && saved.isNotEmpty) AppConfig.setServer(saved);
    token = await store.readToken();
    name = store.getString(LocalStore.kName) ?? '';
    email = store.getString(LocalStore.kEmail) ?? '';
    api.token = token;
    api.onUnauthorized = _expired;
    locked = token != null && biometricEnabled;
    ready = true;
    notifyListeners();
  }

  /// The office renamed the employee: show and keep the new name without signing in again.
  void updateName(String newName) {
    final n = newName.trim();
    if (n.isEmpty || n == name || token == null) return;
    name = n;
    store.setString(LocalStore.kName, n);
    notifyListeners();
  }

  // ---- server address ----
  String get server => AppConfig.apiBaseUrl;

  Future<void> setServer(String url) async {
    final changed = AppConfig.isConfigured && AppConfig.apiBaseUrl != url;
    if (changed && token == null) {
      // a different server: nothing cached or saved for the old one applies any more
      await store.clearSession();
    }
    AppConfig.setServer(url);
    await store.setString(LocalStore.kServer, url);
    notifyListeners();
  }

  // ---- sign in ----
  Future<void> requestCode(String email) => repo.requestCode(email.trim());

  Future<void> verify(String email, String code) async {
    final r = await repo.verify(email.trim(), code);
    // punches saved for a different person must never be sent under this sign-in
    if (store.readQueue().isNotEmpty &&
        store.getString(LocalStore.kEmail) != email.trim()) {
      await store.writeQueue([]);
    }
    await store.setString(LocalStore.kEmail, email.trim());
    await store.setString(LocalStore.kName, r.name);
    await store.writeToken(r.token);
    this.email = email.trim();
    name = r.name;
    token = r.token;
    api.token = token;
    locked = false;
    notifyListeners();
  }

  /// Returns a message when the person cannot sign out yet.
  Future<String?> signOut() async {
    if (store.readQueue().isNotEmpty)
      return 'Wait until your saved punches are sent, then sign out.';
    try {
      await repo.logout();
    } catch (_) {
      /* revoke is best effort; the local session ends either way */
    }
    await _clear();
    return null;
  }

  void _expired() {
    if (token != null) _clear();
  }

  Future<void> _clear() async {
    token = null;
    name = '';
    locked = false;
    api.token = null;
    await store.clearSession();
    notifyListeners();
  }

  // ---- fingerprint / face lock ----
  Future<bool> biometricsAvailable() => biometrics.available();

  Future<bool> setBiometricLock(bool on) async {
    if (on && !await biometrics.authenticate('Turn on the app lock'))
      return false;
    await store.setBool(LocalStore.kBio, on);
    notifyListeners();
    return true;
  }

  Future<bool> unlock() async {
    final ok = await biometrics.authenticate('Unlock Staff');
    if (ok) {
      locked = false;
      notifyListeners();
    }
    return ok;
  }

  void lock() {
    if (signedIn && biometricEnabled && !locked) {
      locked = true;
      notifyListeners();
    }
  }
}
