import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../data/staff_repository.dart';
import '../models/misc.dart';
import '../models/punch.dart';
import '../models/requests.dart';
import 'safe_notify.dart';

/// Network reachability for the "You are offline" banner and to flush saved punches.
class ConnectivityController extends ChangeNotifier with SafeNotify {
  ConnectivityController({Connectivity? connectivity}) {
    final c = connectivity ?? Connectivity();
    c.checkConnectivity().then(_update);
    _sub = c.onConnectivityChanged.listen(_update);
  }

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool online = true;
  VoidCallback? onBackOnline;

  void _update(List<ConnectivityResult> r) {
    final now = !r.contains(ConnectivityResult.none) && r.isNotEmpty;
    if (now == online) return;
    online = now;
    notifyListeners();
    if (now) onBackOnline?.call();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class ScheduleController extends ChangeNotifier with SafeNotify {
  ScheduleController(this.repo);
  final StaffRepository repo;

  List<ScheduleShift> shifts = [];
  bool loaded = false;
  String? error;

  Future<void> load() async {
    try {
      shifts = await repo.schedule();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loaded = true;
    notifyListeners();
  }
}

class RequestsController extends ChangeNotifier with SafeNotify {
  RequestsController(this.repo) : leaveTypes = repo.cachedLeaveTypes();
  final StaffRepository repo;

  RequestsData? data;
  List<String> leaveTypes;
  String? error;
  bool offline = false;

  Future<void> load() async {
    try {
      data = await repo.requests();
      if (data!.leaveTypes.isNotEmpty) leaveTypes = data!.leaveTypes;
      error = null;
      offline = false;
    } on ApiException catch (e) {
      error = e.message;
      offline = e.offline;
    }
    notifyListeners();
  }

  /// Throws [ApiException] so the form can show the reason.
  Future<String?> save(Map<String, dynamic> body, {String? id}) async {
    final saved = await repo.saveRequest(body, id: id);
    await load();
    return saved;
  }

  Future<void> cancel(String id) async {
    await repo.cancelRequest(id);
    await load();
  }
}

class PayslipsController extends ChangeNotifier with SafeNotify {
  PayslipsController(this.repo);
  final StaffRepository repo;

  List<Payslip> items = [];
  bool loaded = false;
  String? error;

  Future<void> load() async {
    try {
      items = await repo.payslips();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loaded = true;
    notifyListeners();
  }
}

class InboxController extends ChangeNotifier with SafeNotify {
  InboxController(this.repo) {
    _timer = Timer.periodic(AppConfig.pollInterval, (_) => load());
    load();
  }
  final StaffRepository repo;

  InboxData data = const InboxData();
  bool loaded = false;
  String? error;
  Timer? _timer;

  int get unread => data.unread;

  Future<void> load() async {
    try {
      data = await repo.inbox();
      error = null;
    } on ApiException catch (e) {
      if (!e.offline) error = e.message;
    }
    loaded = true;
    notifyListeners();
  }

  /// Opening a message marks it read at once; the server confirms in the background.
  Future<void> markRead(InboxMessage m) async {
    if (!m.unread) return;
    final items = data.items
        .map((x) => x.id == m.id ? x.markRead() : x)
        .toList();
    data = InboxData(items: items, unread: items.where((x) => x.unread).length);
    notifyListeners();
    try {
      data = await repo.markInboxRead([m.id]);
      notifyListeners();
    } catch (_) {
      /* shown again on the next refresh */
    }
  }

  Future<void> send({
    required String subject,
    required String body,
    String? image,
    String? thumb,
  }) async {
    data = await repo.sendMessage(
      subject: subject,
      body: body,
      image: image,
      thumb: thumb,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class NotificationsController extends ChangeNotifier with SafeNotify {
  NotificationsController(this.repo) {
    data = repo.cachedNotifications() ?? const NotificationsData();
    _timer = Timer.periodic(AppConfig.pollInterval, (_) => load());
    load();
  }
  final StaffRepository repo;

  late NotificationsData data;
  bool loaded = false;
  Timer? _timer;

  int get unread => data.unread;

  Future<void> load() async {
    try {
      data = await repo.notifications();
    } on ApiException catch (_) {
      /* keep the cached list */
    }
    loaded = true;
    notifyListeners();
  }

  /// [action]: read | unread | remove. Shown at once, confirmed by the server afterwards.
  /// Returns an error message when the server refused (the list is reloaded).
  Future<String?> act(
    String action, {
    List<String> ids = const [],
    bool all = false,
  }) async {
    final set = ids.toSet();
    final items = action == 'remove'
        ? data.items.where((n) => !(all || set.contains(n.id))).toList()
        : data.items
              .map(
                (n) => all || set.contains(n.id)
                    ? n.withRead(action == 'read')
                    : n,
              )
              .toList();
    data = NotificationsData(
      items: items,
      unread: items.where((n) => !n.read).length,
    );
    notifyListeners();
    try {
      data = await repo.updateNotifications(action, ids: ids, all: all);
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      await load();
      return e.offline
          ? 'No connection. Try again when you are online.'
          : e.message;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
