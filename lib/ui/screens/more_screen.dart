import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key, required this.active});
  final bool active;

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  bool _bioAvailable = false;
  String _version = '';
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final ok = await context.read<AuthController>().biometricsAvailable();
    String v = '';
    try {
      final i = await PackageInfo.fromPlatform();
      v = 'Version ${i.version} (${i.buildNumber})';
    } catch (_) {}
    if (mounted) {
      setState(() {
        _bioAvailable = ok;
        _version = v;
      });
    }
  }

  Future<void> _toggleBio(bool on) async {
    final ok = await context.read<AuthController>().setBiometricLock(on);
    if (mounted)
      setState(
        () => _msg = ok ? '' : 'Could not set up the lock. Make sure a screen lock is set on your phone.',
      );
  }

  Future<void> _signOut() async {
    final err = await context.read<AuthController>().signOut();
    if (err != null && mounted) setState(() => _msg = err);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final c = context.colors;
    final on = auth.biometricEnabled;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const PageTitle('More', subtitle: 'Security and your account.'),
        // The fingerprint / face lock needs a phone; hidden in the browser version.
        if (!kIsWeb)
        AppCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: on,
            onChanged: _bioAvailable ? _toggleBio : null,
            title: const Text(
              'Fingerprint / Face lock',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _bioAvailable
                  ? (on
                        ? 'On: the app asks for your fingerprint, face or phone PIN when you come back to it.'
                        : 'Ask for your fingerprint, face or phone PIN when you open the app.')
                  : 'Not available on this phone.',
              style: TextStyle(color: c.mute),
            ),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.person_outline, color: c.mute),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      auth.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      auth.email,
                      style: TextStyle(color: c.mute, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            _msg,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.out, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: c.out,
            side: BorderSide(color: c.out),
          ),
          onPressed: _signOut,
          child: const Text('Sign out'),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(_version, style: TextStyle(color: c.mute, fontSize: 13)),
        ),
      ],
    );
  }
}
