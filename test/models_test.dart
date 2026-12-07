import 'package:flutter_test/flutter_test.dart';
import 'package:staff/models/misc.dart';
import 'package:staff/models/punch.dart';
import 'package:staff/models/requests.dart';

void main() {
  group('PunchStatus', () {
    final json = {
      'state': 'in',
      'since': '2026-11-27T05:00:00.000Z',
      'lastOut': null,
      'workedMinutes': 30,
      'team': 'Team A',
      'site': 'Site A',
      'shift': null,
      'leave': null,
      'sessions': [
        {'site': 'Site A', 'from': '2026-11-27T05:00:00.000Z', 'to': null, 'minutes': 0}
      ],
      'serverTime': '2026-11-27T06:00:00.000Z',
    };

    test('parses the server answer', () {
      final s = PunchStatus.fromJson(json);
      expect(s.punchedIn, isTrue);
      expect(s.workedMinutes, equals(30));
      expect(s.site, equals('Site A'));
      expect(s.sessions.length, equals(1));
      expect(s.onLeave, isFalse);
    });

    test('survives a cache round trip', () {
      final s = PunchStatus.fromJson(json);
      final again = PunchStatus.fromJson(s.toJson());
      expect(again.punchedIn, isTrue);
      expect(again.since, equals(s.since));
      expect(again.team, equals('Team A'));
    });

    test('approved leave while not punched in means day off', () {
      final s = PunchStatus.fromJson({
        'state': 'out',
        'serverTime': '2026-11-27T06:00:00.000Z',
        'leave': {'id': 'x', 'leaveType': 'Annual Leave', 'from': '27-11-2026', 'to': '29-11-2026'},
      });
      expect(s.onLeave, isTrue);
      expect(s.leave!.range, equals('27-11-2026 to 29-11-2026'));
    });
  });

  group('QueuedPunch', () {
    test('omits missing location and flags offline punches', () {
      const p = QueuedPunch(type: 'in', clientId: 'a', clientTime: '2026-11-27T05:00:00.000Z');
      final j = p.toJson();
      expect(j.containsKey('lat'), isFalse);
      expect(j['offline'], isTrue);
      expect(p.toJson(offline: false).containsKey('offline'), isFalse);
    });

    test('round trips through JSON', () {
      const p = QueuedPunch(type: 'out', clientId: 'b', clientTime: 't', lat: 24.5, lng: 46.7, accuracy: 12);
      final q = QueuedPunch.fromJson(p.toJson());
      expect(q.lat, equals(24.5));
      expect(q.accuracy, equals(12));
      expect(q.type, equals('out'));
    });
  });

  group('RequestItem', () {
    test('is named after the leave type', () {
      final r = RequestItem.fromJson({'id': '1', 'type': 'vacation', 'leaveType': 'Sick Leave', 'status': 'pending', 'from': '01-12-2026', 'to': '03-12-2026'});
      expect(r.title, equals('Sick Leave'));
      expect(r.summary, equals('01-12-2026 to 03-12-2026'));
      expect(r.isPending, isTrue);
    });

    test('advance and maintenance summaries', () {
      final a = RequestItem.fromJson({'id': '2', 'type': 'advance', 'advType': 'Employee loan', 'amount': 1200, 'status': 'approved'});
      expect(a.title, equals('Employee loan'));
      expect(a.summary, equals('Amount ريال 1200 · Employee loan'));
      final m = RequestItem.fromJson({'id': '3', 'type': 'maintenance', 'mType': 'Oil change', 'vehicle': 'Hilux', 'status': 'pending'});
      expect(m.summary, equals('Oil change · Hilux'));
    });
  });

  group('LeaveBalance', () {
    test('reads totals and the reset cycle', () {
      final b = LeaveBalance.fromJson({
        'total': 21, 'used': 5, 'pending': 1, 'available': 16, 'over': false, 'year': 2026,
        'types': ['Annual Leave'], 'cycle': {'resetsOn': '01-01-2027', 'daysLeft': 35},
      });
      expect(b.available, equals(16));
      expect(b.daysLeft, equals(35));
      expect(b.total, equals(21));
    });

    test('missing total stays null (not set by the office)', () {
      expect(LeaveBalance.fromJson({'available': 0}).total, isNull);
    });
  });

  group('Inbox', () {
    test('dir "out" is a message from the office; unread only counts for those', () {
      final fromOffice = InboxMessage.fromJson({'id': '1', 'dir': 'out', 'status': 'unread', 'subject': 'Hi', 'at': ''});
      final mine = InboxMessage.fromJson({'id': '2', 'dir': 'in', 'status': 'sent', 'at': ''});
      expect(fromOffice.received, isTrue);
      expect(fromOffice.unread, isTrue);
      expect(fromOffice.markRead().unread, isFalse);
      expect(mine.received, isFalse);
      expect(mine.unread, isFalse);
      expect(mine.title, equals('Message'));
    });
  });

  group('Payslip', () {
    test('reads advances with remaining balance', () {
      final p = Payslip.fromJson({
        'id': '2026|October', 'year': '2026', 'month': 'October', 'net': 4500, 'overtime': 300, 'payable': 4100,
        'totalDeductions': 700,
        'advances': [{'name': 'Advance salary', 'amount': 500, 'total': 1000, 'remaining': 500}],
      });
      expect(p.advances.single.remaining, equals(500));
      expect(p.payable, equals(4100));
    });
  });
}
