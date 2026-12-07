import 'package:intl/intl.dart';

final _time = DateFormat.jm();
final _timeSec = DateFormat('h:mm:ss a');
final _longDate = DateFormat('EEEE, d MMMM');
final _shiftDate = DateFormat('EEEE, d MMM');
final _when = DateFormat('d MMM, h:mm a');
final _money = NumberFormat('#,##0.00', 'en');

String fmtTime(DateTime d) => _time.format(d.toLocal());
String fmtClock(DateTime d) => _timeSec.format(d);
String fmtLongDate(DateTime d) => _longDate.format(d);

/// "8h 05m" from seconds.
String fmtHours(num seconds) {
  final m = seconds ~/ 60;
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

/// Date + time of an ISO timestamp, or '' when it cannot be read.
String fmtWhen(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  return d == null ? '' : _when.format(d.toLocal());
}

/// "08:00" -> "8:00 AM"
String fmtHm(String t) {
  final p = t.split(':');
  if (p.length < 2) return t;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null) return t;
  return _time.format(DateTime(2000, 1, 1, h, m));
}

String fmtMoney(num v) => 'ريال ${_money.format(v)}';

/// yyyy-MM-dd of a local date.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// ISO timestamp with millisecond precision (the server parses it with JS Date).
String isoMs(DateTime d) => DateTime.fromMillisecondsSinceEpoch(
  d.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

/// The main system shows dates as DD-MM-YYYY; the API accepts yyyy-MM-dd.
String dmyToIso(String v) {
  final m = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(v);
  return m == null ? v : '${m[3]}-${m[2]}-${m[1]}';
}

/// "Today · Friday, 27 Nov", "Tomorrow · ..." or just the date.
String dayLabel(String iso, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final f = _shiftDate.format(d);
  if (iso == isoDate(n)) return 'Today · $f';
  if (iso == isoDate(DateTime(n.year, n.month, n.day + 1)))
    return 'Tomorrow · $f';
  return f;
}

/// Arabic-Indic digits -> ASCII; everything but digits dropped (for the sign-in code). Max 6 digits.
String normalizeCode(String v) {
  final b = StringBuffer();
  for (final c in v.runes) {
    if (c >= 0x0660 && c <= 0x0669) {
      b.writeCharCode(c - 0x0660 + 0x30);
    } else if (c >= 0x30 && c <= 0x39) {
      b.writeCharCode(c);
    }
  }
  final s = b.toString();
  return s.length > 6 ? s.substring(0, 6) : s;
}
