import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/punch.dart';

/// Everything kept on the phone. The sign-in token lives in the platform's secure
/// storage (Keychain / Keystore); caches and the offline punch queue in preferences.
class LocalStore {
  LocalStore(this._prefs, [FlutterSecureStorage? secure])
    : _secure =
          secure ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static const kEmail = 'email';
  static const kName = 'name';
  static const kStatus = 'cache_status';
  static const kSchedule = 'cache_schedule';
  static const kPayslips = 'cache_payslips';
  static const kNotifications = 'cache_notifications';
  static const kLeaveTypes = 'cache_leave_types';
  static const kQueue = 'punch_queue';
  static const kBio = 'bio_lock';
  static const kServer = 'server_url';

  Future<String?> readToken() async {
    try {
      return await _secure.read(key: 'token');
    } catch (_) {
      return null;
    }
  }

  Future<void> writeToken(String? token) async {
    try {
      if (token == null) {
        await _secure.delete(key: 'token');
      } else {
        await _secure.write(key: 'token', value: token);
      }
    } catch (_) {
      /* secure storage unavailable: the user simply signs in again next time */
    }
  }

  String? getString(String key) => _prefs.getString(key);
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);
  bool getBool(String key) => _prefs.getBool(key) ?? false;
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);
  Future<void> remove(String key) => _prefs.remove(key);

  Object? getJson(String key) {
    final s = _prefs.getString(key);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  Future<void> setJson(String key, Object value) =>
      _prefs.setString(key, jsonEncode(value));

  // ---- offline punch queue ----
  List<QueuedPunch> readQueue() {
    final j = getJson(kQueue);
    if (j is! List) return [];
    return j
        .whereType<Map>()
        .map((e) => QueuedPunch.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> writeQueue(List<QueuedPunch> q) =>
      setJson(kQueue, q.map((e) => e.toJson()).toList());

  /// Forget everything about the signed-in person (the e-mail is kept to prefill the next sign-in).
  Future<void> clearSession() async {
    await writeToken(null);
    for (final k in [
      kName,
      kStatus,
      kSchedule,
      kPayslips,
      kNotifications,
      kBio,
    ]) {
      await _prefs.remove(k);
    }
  }
}
