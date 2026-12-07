import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:staff/core/api_client.dart';
import 'package:staff/core/config.dart';

void main() {
  setUp(() => AppConfig.setServer('https://example.test'));

  test('gateway errors count as offline', () async {
    final api = ApiClient(client: MockClient((_) async => http.Response('bad gateway', 502)));
    expect(
      () => api.get('/api/punch/status'),
      throwsA(isA<ApiException>().having((e) => e.offline, 'offline', true)),
    );
  });

  test('server errors with a message are not offline', () async {
    final api = ApiClient(client: MockClient((_) async => http.Response('{"error":"Nope"}', 400)));
    expect(
      () => api.get('/x'),
      throwsA(isA<ApiException>()
          .having((e) => e.offline, 'offline', false)
          .having((e) => e.message, 'message', 'Nope')),
    );
  });
}
