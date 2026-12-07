import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../models/misc.dart';
import '../../state/feature_controllers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/list_row.dart';

/// The bell: payslips, decisions on requests, inbox messages and the weekly vehicle check.
/// Pops with the tab to open ('req' | 'pay' | 'inbox') when a notification points to one.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _spin = false;

  Future<void> _refresh() async {
    setState(() => _spin = true);
    await context.read<NotificationsController>().load();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (mounted) setState(() => _spin = false);
  }

  Future<void> _act(
    String action, {
    List<String> ids = const [],
    bool all = false,
  }) async {
    final err = await context.read<NotificationsController>().act(
      action,
      ids: ids,
      all: all,
    );
    if (err != null && mounted) showToast(context, err, kind: ToastKind.bad);
  }

  IconData _icon(String kind) => switch (kind) {
    'approved' => Icons.check,
    'denied' => Icons.close,
    'reminder' => Icons.water_drop_outlined,
    'message' => Icons.mail_outline,
    _ => Icons.receipt_long_outlined,
  };

  void _open(AppNotification n) {
    if (!n.read) _act('read', ids: [n.id]);
    if (n.tab == 'req' || n.tab == 'pay' || n.tab == 'inbox')
      Navigator.pop(context, n.tab);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.watch<NotificationsController>();
    final c = context.colors;
    final items = nc.data.items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          RoundIconButton(
            icon: Icons.refresh,
            tooltip: 'Refresh',
            spinning: _spin,
            onPressed: _refresh,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            'Payslips, decisions on your requests and vehicle reminders.',
            style: TextStyle(color: c.mute),
          ),
          if (items.any((n) => !n.read))
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _act('read', all: true),
                child: const Text('Mark all as read'),
              ),
            ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const EmptyBox('No notifications yet.')
          else
            for (final n in items)
              Dismissible(
                key: ValueKey('nt-${n.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: c.out,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                onDismissed: (_) => _act('remove', ids: [n.id]),
                child: ListRow(
                  tint: !n.read,
                  onTap: () => _open(n),
                  leading: IconBubble(
                    _icon(n.kind),
                    color: n.kind == 'denied'
                        ? c.out
                        : (n.kind == 'reminder' ? c.warn : c.inColor),
                  ),
                  title: n.title,
                  lines: [n.body, fmtWhen(n.at)],
                  trailing: IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Remove this notification',
                    icon: Icon(Icons.close, size: 20, color: c.mute),
                    onPressed: () => _act('remove', ids: [n.id]),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
