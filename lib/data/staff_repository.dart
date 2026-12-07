import '../core/api_client.dart';
import '../models/misc.dart';
import '../models/punch.dart';
import '../models/requests.dart';
import 'local_store.dart';

/// All calls to the staff server, with offline fallbacks
/// (status, schedule, payslips and notifications are cached for reading offline).
class StaffRepository {
  StaffRepository(this.api, this.store);

  final ApiClient api;
  final LocalStore store;

  // ---- auth ----
  Future<void> requestCode(String email) async {
    await api.post('/api/auth/request-code', {'email': email});
  }

  Future<({String token, String name})> verify(
    String email,
    String code,
  ) async {
    final d = await api.post('/api/auth/verify', {
      'email': email,
      'code': code,
    });
    return (
      token: d['token'].toString(),
      name: (d['name'] ?? email).toString(),
    );
  }

  Future<void> logout() => api.post('/api/auth/logout');

  // ---- punch ----
  Future<PunchStatus> status() async {
    final s = PunchStatus.fromJson(await api.get('/api/punch/status'));
    await store.setJson(LocalStore.kStatus, s.toJson());
    return s;
  }

  PunchStatus? cachedStatus() {
    final j = store.getJson(LocalStore.kStatus);
    return j is Map ? PunchStatus.fromJson(Map<String, dynamic>.from(j)) : null;
  }

  Future<PunchStatus> punch(Map<String, dynamic> body) async {
    final s = PunchStatus.fromJson(await api.post('/api/punch', body));
    await store.setJson(LocalStore.kStatus, s.toJson());
    return s;
  }

  Future<PunchStatus> returnToWork(String leaveId) async =>
      PunchStatus.fromJson(
        await api.post('/api/requests/return', {'id': leaveId}),
      );

  // ---- schedule ----
  Future<List<ScheduleShift>> schedule() async {
    try {
      final d = await api.get('/api/schedule');
      await store.setJson(LocalStore.kSchedule, d['shifts'] ?? []);
      return _shifts(d['shifts']);
    } on ApiException catch (e) {
      if (!e.offline) rethrow;
      return _shifts(store.getJson(LocalStore.kSchedule));
    }
  }

  List<ScheduleShift> _shifts(Object? v) => v is List
      ? v
            .whereType<Map>()
            .map((e) => ScheduleShift.fromJson(Map<String, dynamic>.from(e)))
            .toList()
      : [];

  // ---- requests ----
  Future<RequestsData> requests() async {
    final d = RequestsData.fromJson(await api.get('/api/requests'));
    if (d.leaveTypes.isNotEmpty)
      await store.setJson(LocalStore.kLeaveTypes, d.leaveTypes);
    return d;
  }

  List<String> cachedLeaveTypes() {
    final j = store.getJson(LocalStore.kLeaveTypes);
    final l = j is List ? j.map((e) => e.toString()).toList() : <String>[];
    return l.isEmpty
        ? const [
            'Annual Leave',
            'Sick Leave',
            'Emergency Leave',
            'Unpaid Leave',
          ]
        : l;
  }

  /// Creates a request, or updates [id] in place when given. Returns the id of the saved request when known.
  Future<String?> saveRequest(Map<String, dynamic> body, {String? id}) async {
    final d = id == null
        ? await api.post('/api/requests', body)
        : await api.post('/api/requests/update', {...body, 'id': id});
    final items = d['items'];
    if (items is List && items.isNotEmpty && items.first is Map)
      return (items.first as Map)['id']?.toString();
    return id;
  }

  Future<void> cancelRequest(String id) =>
      api.post('/api/requests/cancel', {'id': id});

  // ---- payslips ----
  Future<List<Payslip>> payslips() async {
    try {
      final d = await api.get('/api/payslips');
      await store.setJson(LocalStore.kPayslips, d['items'] ?? []);
      return _slips(d['items']);
    } on ApiException catch (e) {
      if (!e.offline) rethrow;
      return _slips(store.getJson(LocalStore.kPayslips));
    }
  }

  List<Payslip> _slips(Object? v) => v is List
      ? v
            .whereType<Map>()
            .map((e) => Payslip.fromJson(Map<String, dynamic>.from(e)))
            .toList()
      : [];

  // ---- inbox ----
  Future<InboxData> inbox() async =>
      InboxData.fromJson(await api.get('/api/inbox'));

  Future<InboxData> sendMessage({
    required String subject,
    required String body,
    String? image,
    String? thumb,
  }) async => InboxData.fromJson(
    await api.post('/api/inbox', {
      'subject': subject,
      'body': body,
      if (image != null) 'image': image,
      if (thumb != null) 'thumb': thumb,
    }),
  );

  Future<InboxData> markInboxRead(List<String> ids) async =>
      InboxData.fromJson(await api.post('/api/inbox/read', {'ids': ids}));

  // ---- notifications ----
  Future<NotificationsData> notifications() async {
    final d = await api.get('/api/notifications');
    await store.setJson(LocalStore.kNotifications, d);
    return NotificationsData.fromJson(d);
  }

  NotificationsData? cachedNotifications() {
    final j = store.getJson(LocalStore.kNotifications);
    return j is Map
        ? NotificationsData.fromJson(Map<String, dynamic>.from(j))
        : null;
  }

  Future<NotificationsData> updateNotifications(
    String action, {
    List<String> ids = const [],
    bool all = false,
  }) async => NotificationsData.fromJson(
    await api.post(
      '/api/notifications/update',
      all ? {'action': action, 'all': true} : {'action': action, 'ids': ids},
    ),
  );
}
