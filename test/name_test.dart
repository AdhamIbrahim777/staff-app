import 'package:flutter_test/flutter_test.dart';
import 'package:staff/models/punch.dart';

void main() {
  test('status carries the current employee name', () {
    final s = PunchStatus.fromJson({
      'state': 'out',
      'name': 'Sam New',
      'serverTime': '2026-01-01T00:00:00Z',
    });
    expect(s.name, 'Sam New');
    expect(PunchStatus.fromJson(s.toJson()).name, 'Sam New');
    expect(s.copyWith(punchedIn: true).name, 'Sam New');
  });

  test('older servers without a name keep working', () {
    final s = PunchStatus.fromJson({'state': 'out', 'serverTime': '2026-01-01T00:00:00Z'});
    expect(s.name, '');
  });
}
