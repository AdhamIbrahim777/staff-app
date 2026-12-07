// Small, forgiving JSON readers: the main system is the source of truth and its
// fields are sometimes numbers, sometimes strings, sometimes missing.

String jsStr(Object? v, [String fallback = '']) =>
    v == null ? fallback : v.toString();

String? jsStrN(Object? v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

int jsInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

int? jsIntN(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double jsNum(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

bool jsBool(Object? v) => v == true;

DateTime? jsDate(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString());

Map<String, dynamic> jsMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> jsMaps(Object? v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

List<String> jsStrings(Object? v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];
