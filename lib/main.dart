import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'data/device_services.dart';
import 'data/local_store.dart';
import 'data/staff_repository.dart';
import 'state/auth_controller.dart';

Future<void> main() async {
  // Last-resort guard: an unexpected error must never leave a blank or frozen screen.
  await runZonedGuarded(_start, (error, stack) {
    if (kDebugMode) debugPrint('Unhandled error: $error\n$stack');
  });
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.dumpErrorToConsole(details);
  };
  // Phone-only settings; a browser tab has no orientation lock or system bars.
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    // Draw behind the status and navigation bars (edge-to-edge), like a native app.
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  final store = LocalStore(await SharedPreferences.getInstance());
  final api = ApiClient();
  final repo = StaffRepository(api, store);
  final auth = AuthController(
    api: api,
    repo: repo,
    store: store,
    biometrics: BiometricService(),
  );
  await auth.init();

  runApp(
    MultiProvider(
      providers: [
        Provider<StaffRepository>.value(value: repo),
        Provider<LocationService>.value(value: LocationService()),
        Provider<PhotoService>.value(value: PhotoService()),
        ChangeNotifierProvider<AuthController>.value(value: auth),
      ],
      child: const StaffApp(),
    ),
  );
}
