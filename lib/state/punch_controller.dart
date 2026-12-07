import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../data/device_services.dart';
import '../data/local_store.dart';
import '../data/staff_repository.dart';
import '../models/punch.dart';

/// Punch in/out with GPS fix, offline queue
/// (a punch made without internet is saved on the phone and sent later), server clock offset.
class PunchController extends ChangeNotifier {
  PunchController({
    required this.repo,
    required this.store,
    required this.location,
    this.onName,
  }) {
    status = repo.cachedStatus();
    queue = store.readQueue();
    _poll = Timer.periodic(AppConfig.pollInterval, (_) {
      if (!busy && queue.isEmpty) load();
    });
    _sync = Timer.periodic(AppConfig.syncInterval, (_) {
      if (queue.isNotEmpty) sync();
    });
    load();
    if (queue.isNotEmpty) sync();
  }

  final StaffRepository repo;
  final LocalStore store;
  final LocationService location;

  /// Called with the employee's current name whenever the server reports it.
  final void Function(String name)? onName;

  PunchStatus? status;
  Duration offset = Duration.zero;
  List<QueuedPunch> queue = [];
  String? message;
  bool messageBad = false;
  bool busy = false;
  bool _syncing = false;
  bool _disposed = false;
  Timer? _poll;
  Timer? _sync;

  /// The server's idea of "now" (the phone clock may be wrong).
  DateTime get now => DateTime.now().add(offset);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _msg(String? text, [bool bad = false]) {
    message = text;
    messageBad = bad;
    _notify();
  }

  void clearMessage() => _msg(null);

  void _set(PunchStatus s) {
    status = s;
    offset = s.serverTime.difference(DateTime.now());
    if (s.name.isNotEmpty) onName?.call(s.name);
    _notify();
  }

  Future<void> load() async {
    try {
      _set(await repo.status());
    } on ApiException catch (e) {
      if (!e.offline) {
        _msg(e.message, true);
      }
    }
  }

  Future<void> punch() async {
    final s = status;
    if (s == null) return _msg('Connect once to load your status.', true);
    final type = s.punchedIn ? 'out' : 'in';
    busy = true;
    _msg('Getting your location…');

    final fix = await location.current();
    final p = QueuedPunch(
      type: type,
      clientId: const Uuid().v4(),
      clientTime: isoMs(now),
      lat: fix?.lat,
      lng: fix?.lng,
      accuracy: fix?.accuracy,
    );
    try {
      // Never jump the queue: older saved punches must reach the server first.
      if (queue.isNotEmpty) throw ApiException('', offline: true);
      final d = await repo.punch(p.toJson(offline: false));
      _set(d);
      HapticFeedback.mediumImpact();
      final when = d.punchTime == null ? '' : fmtTime(d.punchTime!);
      _msg(
        '${type == 'in' ? 'Punched in at ' : 'Punched out at '}$when'
        '${d.site.isNotEmpty ? ' · ${d.site}' : ''}'
        '${fix != null ? '.' : '. Location is off or unavailable, so this punch is marked for review. Allow location for this app in your phone settings.'}'
        '${type == 'in' && d.scheduled == false ? ' No shift is scheduled for you right now, so this punch is marked for review.' : ''}',
      );
    } on ApiException catch (e) {
      if (e.offline) {
        queue = [...queue, p];
        await store.writeQueue(queue);
        _localPunch(p);
        _msg(
          '${type == 'in' ? 'Punch in' : 'Punch out'} saved at ${fmtTime(DateTime.parse(p.clientTime))}. It will send when you are online.',
        );
        unawaited(sync());
      } else {
        _msg(e.message, true);
      }
    } catch (_) {
      _msg('Something went wrong. Please try again.', true);
    }
    busy = false;
    _notify();
  }

  /// The employee is on approved leave and chose to cancel it and work.
  Future<void> returnToWork() async {
    final lv = status?.leave;
    if (lv == null) return;
    busy = true;
    _msg('Cancelling your leave…');
    try {
      _set(await repo.returnToWork(lv.id));
      _msg('Your leave was cancelled. You can punch in now.');
    } on ApiException catch (e) {
      if (e.offline) {
        _msg('You need an internet connection to cancel your leave.', true);
      } else {
        _msg(e.message, true);
        await load();
      }
    } catch (_) {
      _msg('Something went wrong. Please try again.', true);
    }
    busy = false;
    _notify();
  }

  void _localPunch(QueuedPunch p) {
    var s = status!;
    final t = DateTime.parse(p.clientTime);
    if (p.type == 'in') {
      s = s.copyWith(
        punchedIn: true,
        since: t,
        site: s.shift?.site ?? '',
        clearShift: true,
      );
    } else {
      var worked = s.workedMinutes;
      var sessions = s.sessions;
      if (s.since != null) {
        final m = t.difference(s.since!).inMinutes.clamp(0, 1 << 30);
        worked += m;
        sessions = [
          ...sessions.where((x) => x.to != null),
          WorkSession(
            site: s.site,
            from: s.since!.toUtc().toIso8601String(),
            to: p.clientTime,
            minutes: m,
          ),
        ];
      }
      s = s.copyWith(
        punchedIn: false,
        clearSince: true,
        workedMinutes: worked,
        sessions: sessions,
        site: '',
        lastOut: t,
      );
    }
    final next = s.copyWith(serverTime: now);
    status = next;
    unawaited(store.setJson(LocalStore.kStatus, next.toJson()));
    _notify();
  }

  /// Send saved punches in order. Stops at the first one that cannot reach the server.
  Future<void> sync() async {
    if (_syncing) return;
    _syncing = true;
    try {
      while (queue.isNotEmpty) {
        try {
          _set(await repo.punch(queue.first.toJson()));
          queue = queue.sublist(1);
          await store.writeQueue(queue);
          _notify();
        } on ApiException catch (e) {
          if (e.offline || e.status == 401) break;
          queue = queue.sublist(1);
          await store.writeQueue(queue);
          _msg('A saved punch was rejected: ${e.message}', true);
        }
      }
    } finally {
      _syncing = false;
    }
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _sync?.cancel();
    super.dispose();
  }
}
