import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/config.dart';
import 'data/device_services.dart';
import 'data/staff_repository.dart';
import 'state/auth_controller.dart';
import 'state/feature_controllers.dart';
import 'state/punch_controller.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/lock_screen.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/server_screen.dart';
import 'ui/theme.dart';

class StaffApp extends StatelessWidget {
  const StaffApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Staff',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: ThemeMode.system,
    builder: (context, child) {
      final mq = MediaQuery.of(context);
      final dark = Theme.of(context).brightness == Brightness.dark;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          systemNavigationBarIconBrightness:
              dark ? Brightness.light : Brightness.dark,
        ),
        // Respect the phone's font size setting, but keep the layout from breaking.
        child: MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          // Tap outside a text field to close the keyboard.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: kIsWeb ? _webFrame(context, child) : child,
          ),
        ),
      );
    },
    home: const _AuthGate(),
  );
}

/// In a browser the phone layout is kept in a centred column instead of stretching across
/// a desktop screen. On a phone-sized window it simply fills the width.
Widget _webFrame(BuildContext context, Widget? child) {
  final scheme = Theme.of(context).colorScheme;
  return ColoredBox(
    color: scheme.surfaceContainerHighest,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.ready) return const Scaffold(body: SizedBox.shrink());
    if (!AppConfig.isConfigured) return const ServerScreen(firstTime: true);
    if (!auth.signedIn) {
      // signed out (also when the token was revoked): close any screen opened on top of the app
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
      return const LoginScreen();
    }
    // key: a new sign-in always starts with fresh controllers (nothing of the previous person is kept)
    return SessionScope(key: ValueKey(auth.token), child: const _LockedStack());
  }
}

class _LockedStack extends StatelessWidget {
  const _LockedStack();

  @override
  Widget build(BuildContext context) {
    final locked = context.select<AuthController, bool>((a) => a.locked);
    if (locked) {
      // a screen opened on top of the app (notifications, a message) must not hide the lock
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
    return Stack(
      children: [
        const Positioned.fill(child: HomeShell()),
        if (locked) const Positioned.fill(child: LockScreen()),
      ],
    );
  }
}

/// Controllers that live exactly as long as one sign-in. Also reacts to the app going to
/// the background and back (re-lock after 30 s, refresh, send saved punches).
class SessionScope extends StatefulWidget {
  const SessionScope({super.key, required this.child});
  final Widget child;

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope>
    with WidgetsBindingObserver {
  DateTime? _hiddenAt;
  PunchController? _punch;
  NotificationsController? _notifs;
  InboxController? _inbox;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final auth = context.read<AuthController>();
    // `hidden` is what a browser tab reports when it is put in the background.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _hiddenAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = _hiddenAt == null
          ? Duration.zero
          : DateTime.now().difference(_hiddenAt!);
      _hiddenAt = null;
      if (!auth.locked && away > AppConfig.lockAfter) auth.lock();
      _punch?.sync();
      _notifs?.load();
      _inbox?.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ScheduleController(context.read<StaffRepository>()),
        ),
        ChangeNotifierProvider(
          create: (_) => RequestsController(context.read<StaffRepository>()),
        ),
        ChangeNotifierProvider(
          create: (_) => PayslipsController(context.read<StaffRepository>()),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              _inbox = InboxController(context.read<StaffRepository>()),
        ),
        ChangeNotifierProvider(
          create: (_) => _notifs = NotificationsController(
            context.read<StaffRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => _punch = PunchController(
            repo: ctx.read<StaffRepository>(),
            store: ctx.read<StaffRepository>().store,
            location: ctx.read<LocationService>(),
            onName: ctx.read<AuthController>().updateName,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ConnectivityController()
            ..onBackOnline = () {
              _punch?.sync();
              _notifs?.load();
              _inbox?.load();
            },
        ),
      ],
      child: widget.child,
    );
  }
}
