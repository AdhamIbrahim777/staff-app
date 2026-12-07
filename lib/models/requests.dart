import 'json_util.dart';

class RequestItem {
  const RequestItem({
    required this.id,
    required this.type,
    required this.status,
    this.leaveType = '',
    this.from = '',
    this.to = '',
    this.reason = '',
    this.note = '',
    this.cert = false,
    this.edited,
    this.created,
    this.amount = '',
    this.advType = '',
    this.months = '',
    this.deduction = '',
    this.mType = '',
    this.vehicle = '',
    this.date = '',
    this.cost = '',
    this.next = '',
    this.km = '',
  });

  final String id;
  final String type; // vacation | sick | advance | maintenance
  final String status; // pending | approved | denied
  final String leaveType;
  final String from;
  final String to;
  final String reason;
  final String note;
  final bool cert;
  final String? edited;
  final String? created;
  final String amount;
  final String advType;
  final String months;
  final String deduction;
  final String mType;
  final String vehicle;
  final String date;
  final String cost;
  final String next;
  final String km;

  factory RequestItem.fromJson(Map<String, dynamic> j) => RequestItem(
    id: jsStr(j['id']),
    type: jsStr(j['type']),
    status: jsStr(j['status'], 'pending'),
    leaveType: jsStr(j['leaveType']),
    from: jsStr(j['from']),
    to: jsStr(j['to']),
    reason: jsStr(j['reason']),
    note: jsStr(j['note']),
    cert: jsBool(j['cert']),
    edited: jsStrN(j['edited']),
    created: jsStrN(j['created']),
    amount: jsStr(j['amount']),
    advType: jsStr(j['advType']),
    months: jsStr(j['months']),
    deduction: jsStr(j['deduction']),
    mType: jsStr(j['mType']),
    vehicle: jsStr(j['vehicle']),
    date: jsStr(j['date']),
    cost: jsStr(j['cost']),
    next: jsStr(j['next']),
    km: jsStr(j['km']),
  );

  bool get isPending => status == 'pending';

  /// "Sick Leave", "Annual Leave", "Advance salary", "Maintenance" ...
  String get title {
    switch (type) {
      case 'advance':
        return advType.isEmpty ? 'Advance' : advType;
      case 'maintenance':
        return 'Maintenance';
      default:
        final t = leaveType.trim();
        if (t.isNotEmpty) return t;
        return type == 'sick' ? 'Sick Leave' : 'Leave';
    }
  }

  String get summary {
    switch (type) {
      case 'maintenance':
        return [mType, vehicle].where((e) => e.isNotEmpty).join(' · ');
      case 'advance':
        return 'Amount ريال $amount${advType.isEmpty ? '' : ' · $advType'}';
      default:
        return '$from to $to';
    }
  }

  String get maintenanceDetail =>
      'Date $date${cost.isEmpty ? '' : ' · Cost ريال $cost'}${km.isEmpty ? '' : ' · $km km'}${next.isEmpty ? '' : ' · Next due $next'}';
}

class LeaveBalance {
  const LeaveBalance({
    this.total,
    this.used = 0,
    this.pending = 0,
    this.available = 0,
    this.over = false,
    this.year,
    this.types = const [],
    this.resetsOn,
    this.daysLeft,
  });

  final int? total;
  final int used;
  final int pending;
  final int available;
  final bool over;
  final int? year;
  final List<String> types; // leave types that count against the balance
  final String? resetsOn;
  final int? daysLeft;

  factory LeaveBalance.fromJson(Map<String, dynamic> j) {
    final cycle = jsMap(j['cycle']);
    return LeaveBalance(
      total: jsIntN(j['total']),
      used: jsInt(j['used']),
      pending: jsInt(j['pending']),
      available: jsInt(j['available']),
      over: jsBool(j['over']),
      year: jsIntN(j['year']),
      types: jsStrings(j['types']),
      resetsOn: jsStrN(cycle['resetsOn']),
      daysLeft: jsIntN(cycle['daysLeft']),
    );
  }
}

class Vehicle {
  const Vehicle({this.name = '', this.plate = '', this.team = ''});

  final String name;
  final String plate;
  final String team;

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
    name: jsStr(j['name']),
    plate: jsStr(j['plate']),
    team: jsStr(j['team']),
  );

  String get label =>
      name +
      (plate.isEmpty ? '' : ' · $plate') +
      (team.isEmpty ? '' : ' · Team $team');
}

class RequestsData {
  const RequestsData({
    this.balance,
    this.leaveTypes = const [],
    this.vehicle,
    this.maintenanceTypes = const [],
    this.items = const [],
  });

  final LeaveBalance? balance;
  final List<String> leaveTypes;
  final Vehicle? vehicle;
  final List<String> maintenanceTypes;
  final List<RequestItem> items;

  factory RequestsData.fromJson(Map<String, dynamic> j) {
    final m = jsMap(j['maintenance']);
    return RequestsData(
      balance: j['balance'] is Map
          ? LeaveBalance.fromJson(jsMap(j['balance']))
          : null,
      leaveTypes: jsStrings(j['leaveTypes']),
      vehicle: m['vehicle'] is Map
          ? Vehicle.fromJson(jsMap(m['vehicle']))
          : null,
      maintenanceTypes: jsStrings(m['types']),
      items: jsMaps(j['items']).map(RequestItem.fromJson).toList(),
    );
  }
}
