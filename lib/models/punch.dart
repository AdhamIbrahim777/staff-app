import 'json_util.dart';

class ShiftNow {
  const ShiftNow({this.site = '', this.from, this.to});

  final String site;
  final String? from; // "08:00"
  final String? to;

  factory ShiftNow.fromJson(Map<String, dynamic> j) => ShiftNow(
    site: jsStr(j['site']),
    from: jsStrN(j['from']),
    to: jsStrN(j['to']),
  );

  Map<String, dynamic> toJson() => {'site': site, 'from': from, 'to': to};
}

/// Approved leave that covers today (dates are DD-MM-YYYY as shown by the main system).
class LeaveToday {
  const LeaveToday({
    required this.id,
    required this.leaveType,
    required this.from,
    required this.to,
  });

  final String id;
  final String leaveType;
  final String from;
  final String to;

  factory LeaveToday.fromJson(Map<String, dynamic> j) => LeaveToday(
    id: jsStr(j['id']),
    leaveType: jsStr(j['leaveType'], 'Leave'),
    from: jsStr(j['from']),
    to: jsStr(j['to'], jsStr(j['from'])),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'leaveType': leaveType,
    'from': from,
    'to': to,
  };

  String get range => to.isNotEmpty && to != from ? '$from to $to' : from;
}

class WorkSession {
  const WorkSession({
    required this.site,
    required this.from,
    this.to,
    this.minutes = 0,
  });

  final String site;
  final String from;
  final String? to;
  final int minutes;

  factory WorkSession.fromJson(Map<String, dynamic> j) => WorkSession(
    site: jsStr(j['site']),
    from: jsStr(j['from']),
    to: jsStrN(j['to']),
    minutes: jsInt(j['minutes']),
  );

  Map<String, dynamic> toJson() => {
    'site': site,
    'from': from,
    'to': to,
    'minutes': minutes,
  };
}

class PunchStatus {
  const PunchStatus({
    required this.punchedIn,
    this.since,
    this.lastOut,
    this.workedMinutes = 0,
    this.team = '',
    this.site = '',
    this.shift,
    this.leave,
    this.sessions = const [],
    required this.serverTime,
    this.punchTime,
    this.scheduled,
    this.name = '',
  });

  /// The employee's current name on the main system (empty on an older server).
  final String name;
  final bool punchedIn;
  final DateTime? since;
  final DateTime? lastOut;
  final int workedMinutes;
  final String team;
  final String site;
  final ShiftNow? shift;
  final LeaveToday? leave;
  final List<WorkSession> sessions;
  final DateTime serverTime;

  /// Only present in the answer to a punch.
  final DateTime? punchTime;
  final bool? scheduled;

  bool get onLeave => !punchedIn && leave != null;

  factory PunchStatus.fromJson(Map<String, dynamic> j) {
    final shift = j['shift'];
    final leave = j['leave'];
    return PunchStatus(
      punchedIn: j['state'] == 'in',
      name: jsStr(j['name']),
      since: jsDate(j['since']),
      lastOut: jsDate(j['lastOut']),
      workedMinutes: jsInt(j['workedMinutes']),
      team: jsStr(j['team']),
      site: jsStr(j['site']),
      shift: shift is Map ? ShiftNow.fromJson(jsMap(shift)) : null,
      leave: leave is Map ? LeaveToday.fromJson(jsMap(leave)) : null,
      sessions: jsMaps(j['sessions']).map(WorkSession.fromJson).toList(),
      serverTime: jsDate(j['serverTime']) ?? DateTime.now(),
      punchTime: jsDate(j['punchTime']),
      scheduled: j['scheduled'] is bool ? j['scheduled'] as bool : null,
    );
  }

  /// Used for the offline cache (no punchTime/scheduled: those belong to one answer only).
  Map<String, dynamic> toJson() => {
    'state': punchedIn ? 'in' : 'out',
    'name': name,
    'since': since?.toUtc().toIso8601String(),
    'lastOut': lastOut?.toUtc().toIso8601String(),
    'workedMinutes': workedMinutes,
    'team': team,
    'site': site,
    'shift': shift?.toJson(),
    'leave': leave?.toJson(),
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'serverTime': serverTime.toUtc().toIso8601String(),
  };

  PunchStatus copyWith({
    bool? punchedIn,
    DateTime? since,
    bool clearSince = false,
    DateTime? lastOut,
    int? workedMinutes,
    String? site,
    ShiftNow? shift,
    bool clearShift = false,
    List<WorkSession>? sessions,
    DateTime? serverTime,
  }) => PunchStatus(
    name: name,
    punchedIn: punchedIn ?? this.punchedIn,
    since: clearSince ? null : (since ?? this.since),
    lastOut: lastOut ?? this.lastOut,
    workedMinutes: workedMinutes ?? this.workedMinutes,
    team: team,
    site: site ?? this.site,
    shift: clearShift ? null : (shift ?? this.shift),
    leave: leave,
    sessions: sessions ?? this.sessions,
    serverTime: serverTime ?? this.serverTime,
  );
}

/// A punch waiting on the phone until the server can be reached.
class QueuedPunch {
  const QueuedPunch({
    required this.type,
    required this.clientId,
    required this.clientTime,
    this.lat,
    this.lng,
    this.accuracy,
  });

  final String type; // 'in' | 'out'
  final String clientId;
  final String clientTime; // ISO UTC
  final double? lat;
  final double? lng;
  final int? accuracy;

  factory QueuedPunch.fromJson(Map<String, dynamic> j) => QueuedPunch(
    type: jsStr(j['type']),
    clientId: jsStr(j['clientId']),
    clientTime: jsStr(j['clientTime']),
    lat: j['lat'] == null ? null : jsNum(j['lat']),
    lng: j['lng'] == null ? null : jsNum(j['lng']),
    accuracy: jsIntN(j['accuracy']),
  );

  /// Body of POST /api/punch. A queued punch is flagged offline so the server may
  /// trust the phone's clock for it (main-system rule).
  Map<String, dynamic> toJson({bool offline = true}) => {
    'type': type,
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (accuracy != null) 'accuracy': accuracy,
    'clientId': clientId,
    'clientTime': clientTime,
    if (offline) 'offline': true,
  };
}

class ScheduleShift {
  const ScheduleShift({
    required this.date,
    this.start,
    this.end,
    this.site = '',
    this.team = '',
  });

  final String date; // yyyy-MM-dd
  final String? start;
  final String? end;
  final String site;
  final String team;

  factory ScheduleShift.fromJson(Map<String, dynamic> j) => ScheduleShift(
    date: jsStr(j['date']),
    start: jsStrN(j['start']),
    end: jsStrN(j['end']),
    site: jsStr(j['site']),
    team: jsStr(j['team']),
  );
}
