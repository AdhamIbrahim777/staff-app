import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.offline = false});

  final String message;
  final int? status;

  /// True when the server could not be reached at all (no network, timeout).
  final bool offline;

  @override
  String toString() => message;
}

/// Thin JSON client for the staff server (`/api/*`). 
class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  String? token;

  /// Called when the server answers 401 (token revoked/expired).
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);

  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic> body = const {},
  ]) => _send('POST', path, body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    http.Response res;
    try {
      final future = method == 'GET'
          ? _http.get(uri, headers: headers)
          : _http.post(
              uri,
              headers: headers,
              body: jsonEncode(body ?? const {}),
            );
      res = await future.timeout(AppConfig.requestTimeout);
    } catch (_) {
      throw ApiException('No connection.', offline: true);
    }

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      /* empty or non-JSON body */
    }

    // The server (or the Cloudflare tunnel in front of it) is down or restarting: treat it like
    // being offline, so punches are saved on the phone and sent later instead of being lost.
    const unreachable = {502, 503, 504, 521, 522, 523, 524, 530};
    if (unreachable.contains(res.statusCode)) {
      throw ApiException('No connection.', status: res.statusCode, offline: true);
    }

    final error = data['error'] is String ? data['error'] as String : null;
    if (res.statusCode == 401) {
      onUnauthorized?.call();
      throw ApiException(error ?? 'Please sign in again.', status: 401);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        error ?? 'Something went wrong. Try again.',
        status: res.statusCode,
      );
    }
    return data;
  }
}
