import 'package:flutter_test/flutter_test.dart';
import 'package:staff/core/formatters.dart';

void main() {
  test('fmtHours', () {
    expect(fmtHours(0), equals('0h 00m'));
    expect(fmtHours(3660), equals('1h 01m'));
    expect(fmtHours(8 * 3600 + 5 * 60), equals('8h 05m'));
  });

  test('isoDate pads', () {
    expect(isoDate(DateTime(2026, 3, 5)), equals('2026-03-05'));
  });

  test('dmyToIso converts the main-system date format', () {
    expect(dmyToIso('27-11-2026'), equals('2026-11-27'));
    expect(dmyToIso('2026-11-27'), equals('2026-11-27'));
  });

  test('normalizeCode accepts Arabic-Indic digits and caps at 6', () {
    expect(normalizeCode('١٢٣٤٥٦٧٨'), equals('123456'));
    expect(normalizeCode('12 34-56'), equals('123456'));
  });

  test('isoMs has millisecond precision in UTC', () {
    final s = isoMs(DateTime.utc(2026, 11, 27, 5, 0, 0, 123, 456));
    expect(s, equals('2026-11-27T05:00:00.123Z'));
  });

  test('dayLabel marks today and tomorrow', () {
    final now = DateTime(2026, 11, 27);
    expect(dayLabel('2026-11-27', now: now).startsWith('Today · '), isTrue);
    expect(dayLabel('2026-11-28', now: now).startsWith('Tomorrow · '), isTrue);
    expect(dayLabel('2026-11-30', now: now).contains('·'), isFalse);
  });
}
