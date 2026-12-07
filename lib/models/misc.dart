import 'json_util.dart';

// ---- payslips ----

class SlipLine {
  const SlipLine({
    required this.name,
    required this.amount,
    this.total = 0,
    this.remaining = 0,
  });

  final String name;
  final double amount;
  final double total; // advances only: whole amount to repay
  final double remaining; // advances only

  factory SlipLine.fromJson(Map<String, dynamic> j) => SlipLine(
    name: jsStr(j['name']),
    amount: jsNum(j['amount']),
    total: jsNum(j['total']),
    remaining: jsNum(j['remaining']),
  );
}

class Payslip {
  const Payslip({
    required this.id,
    required this.year,
    required this.month,
    this.code = '',
    this.net = 0,
    this.overtime = 0,
    this.resident = 0,
    this.accommodation = 0,
    this.advances = const [],
    this.other = const [],
    this.totalDeductions = 0,
    this.payable = 0,
  });

  final String id;
  final String year;
  final String month;
  final String code;
  final double net;
  final double overtime;
  final double resident;
  final double accommodation;
  final List<SlipLine> advances;
  final List<SlipLine> other;
  final double totalDeductions;
  final double payable;

  factory Payslip.fromJson(Map<String, dynamic> j) => Payslip(
    id: jsStr(j['id']),
    year: jsStr(j['year']),
    month: jsStr(j['month']),
    code: jsStr(j['code']),
    net: jsNum(j['net']),
    overtime: jsNum(j['overtime']),
    resident: jsNum(j['resident']),
    accommodation: jsNum(j['accommodation']),
    advances: jsMaps(j['advances']).map(SlipLine.fromJson).toList(),
    other: jsMaps(j['other']).map(SlipLine.fromJson).toList(),
    totalDeductions: jsNum(j['totalDeductions']),
    payable: jsNum(j['payable']),
  );
}

// ---- inbox ----

class InboxMessage {
  const InboxMessage({
    required this.id,
    required this.at,
    required this.received,
    this.subject = '',
    this.from = '',
    this.body = '',
    this.note = '',
    this.photo = false,
    this.status = '',
    this.unread = false,
  });

  final String id;
  final String at;

  /// The API calls messages FROM the office dir == 'out' (out of the office) and
  /// messages the employee wrote dir == 'in'.
  final bool received;
  final String subject;
  final String from;
  final String body;
  final String note;
  final bool photo;
  final String status; // received: unread | read ; sent: sent | seen
  final bool unread;

  factory InboxMessage.fromJson(Map<String, dynamic> j) => InboxMessage(
    id: jsStr(j['id']),
    at: jsStr(j['at']),
    received: j['dir'] == 'out',
    subject: jsStr(j['subject']),
    from: jsStr(j['from']),
    body: jsStr(j['body']),
    note: jsStr(j['note']),
    photo: jsBool(j['photo']),
    status: jsStr(j['status']),
    unread: j['dir'] == 'out' && j['status'] == 'unread',
  );

  String get title =>
      subject.isNotEmpty ? subject : (photo ? 'Photo' : 'Message');
  String get text => body.isNotEmpty ? body : note;
  String get preview {
    final p = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return p.length > 110 ? p.substring(0, 110) : p;
  }

  InboxMessage markRead() => InboxMessage(
    id: id,
    at: at,
    received: received,
    subject: subject,
    from: from,
    body: body,
    note: note,
    photo: photo,
    status: 'read',
    unread: false,
  );
}

class InboxData {
  const InboxData({this.items = const [], this.unread = 0});

  final List<InboxMessage> items;
  final int unread;

  factory InboxData.fromJson(Map<String, dynamic> j) => InboxData(
    items: jsMaps(j['items']).map(InboxMessage.fromJson).toList(),
    unread: jsInt(j['unread']),
  );
}

// ---- notifications (the bell) ----

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.tab = '',
    this.read = false,
  });

  final String id;
  final String kind; // approved | denied | payslip | reminder | message
  final String tab; // req | pay | inbox | notif
  final String title;
  final String body;
  final String at;
  final bool read;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: jsStr(j['id']),
    kind: jsStr(j['kind']),
    tab: jsStr(j['tab']),
    title: jsStr(j['title']),
    body: jsStr(j['body']),
    at: jsStr(j['at']),
    read: jsBool(j['read']),
  );

  AppNotification withRead(bool v) => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    at: at,
    tab: tab,
    read: v,
  );
}

class NotificationsData {
  const NotificationsData({this.items = const [], this.unread = 0});

  final List<AppNotification> items;
  final int unread;

  factory NotificationsData.fromJson(Map<String, dynamic> j) =>
      NotificationsData(
        items: jsMaps(j['items']).map(AppNotification.fromJson).toList(),
        unread: jsInt(j['unread']),
      );
}
