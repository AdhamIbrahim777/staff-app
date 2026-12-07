import 'package:flutter_test/flutter_test.dart';
import 'package:staff/core/config.dart';

void main() {
  test('normalizeServer cleans server addresses', () {
    expect(AppConfig.normalizeServer('abc.trycloudflare.com'),
        'https://abc.trycloudflare.com');
    expect(AppConfig.normalizeServer('  https://abc.trycloudflare.com/// '),
        'https://abc.trycloudflare.com');
    expect(AppConfig.normalizeServer('http://10.0.2.2:3000'), isNull);
    expect(AppConfig.normalizeServer('http://10.0.2.2:3000', allowHttp: true),
        'http://10.0.2.2:3000');
    expect(AppConfig.normalizeServer(''), isNull);
    expect(AppConfig.normalizeServer('https://'), isNull);
  });
}
