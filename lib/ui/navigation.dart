import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/feature_controllers.dart';

/// Routes pushed on the app Navigator sit ABOVE the per-sign-in providers, so the controllers a
/// pushed screen needs are handed over explicitly (the standard `.value` re-provide pattern).
Future<T?> pushWithSession<T>(BuildContext context, Widget screen) {
  final inbox = context.read<InboxController>();
  final notifications = context.read<NotificationsController>();
  return Navigator.of(context).push<T>(
    MaterialPageRoute<T>(
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider<InboxController>.value(value: inbox),
          ChangeNotifierProvider<NotificationsController>.value(
            value: notifications,
          ),
        ],
        child: screen,
      ),
    ),
  );
}
