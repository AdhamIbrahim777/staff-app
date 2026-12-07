import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../../state/feature_controllers.dart';
import '../../state/punch_controller.dart';
import '../navigation.dart';
import '../theme.dart';
import 'inbox_screen.dart';
import 'more_screen.dart';
import 'notifications_screen.dart';
import 'payslips_screen.dart';
import 'punch_screen.dart';
import 'requests_screen.dart';
import 'schedule_screen.dart';

/// Signed-in frame: header with the bell, the six tabs, and the offline banner.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _tabs = ['punch', 'sched', 'req', 'pay', 'inbox', 'more'];
  int _index = 0;

  @override
  void initState() {
    super.initState();
    context.read<ScheduleController>().load();
  }

  void _select(int i) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _index = i);
  }

  Future<void> _openBell() async {
    final tab = await pushWithSession<String>(
      context,
      const NotificationsScreen(),
    );
    final i = tab == null ? -1 : _tabs.indexOf(tab);
    if (i >= 0 && mounted) _select(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = context.watch<AuthController>();
    final team = context.select<PunchController, String>(
      (p) => p.status?.team ?? '',
    );
    final bell = context.select<NotificationsController, int>((n) => n.unread);
    final inbox = context.select<InboxController, int>((n) => n.unread);
    final online = context.select<ConnectivityController, bool>(
      (n) => n.online,
    );

    return PopScope(
      // Back button: return to the Punch tab first, only then leave the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/logo.png',
                width: 40,
                height: 40,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    auth.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (team.isNotEmpty)
                    Text(
                      'Team: $team',
                      style: TextStyle(
                        fontSize: 13,
                        color: c.mute,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: bell > 0 ? 'Notifications, $bell unread' : 'Notifications',
            style: IconButton.styleFrom(
              backgroundColor: Colors.grey.withAlpha(40),
              fixedSize: const Size(44, 44),
            ),
            onPressed: _openBell,
            icon: Badge(
              isLabelVisible: bell > 0,
              backgroundColor: c.out,
              textColor: Colors.white,
              label: Text(bell > 99 ? '99+' : '$bell'),
              child: const Icon(Icons.notifications_none, size: 24),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          if (!online)
            Container(
              width: double.infinity,
              color: const Color(0xFF8A5A00),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: const Text(
                'You are offline. Punches are saved on this phone and sent later.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          Expanded(
            // Every tab keeps its state (a half-written request is not lost when you look at the schedule).
            child: IndexedStack(
              index: _index,
              children: [
                const PunchScreen(),
                ScheduleScreen(active: _index == 1),
                RequestsScreen(active: _index == 2),
                PayslipsScreen(active: _index == 3),
                InboxScreen(active: _index == 4),
                MoreScreen(active: _index == 5),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.access_time),
            label: 'Punch',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            label: 'Schedule',
          ),
          const NavigationDestination(
            icon: Icon(Icons.description_outlined),
            label: 'Requests',
          ),
          const NavigationDestination(
            icon: Icon(Icons.payments_outlined),
            label: 'Pay',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: inbox > 0,
              backgroundColor: c.out,
              textColor: Colors.white,
              label: Text(inbox > 99 ? '99+' : '$inbox'),
              child: const Icon(Icons.inbox_outlined),
            ),
            label: 'Inbox',
          ),
          const NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    ));
  }
}
