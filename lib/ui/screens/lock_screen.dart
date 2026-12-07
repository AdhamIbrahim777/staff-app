import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/auth_controller.dart';
import '../theme.dart';

/// Shown over the app while it is locked (fingerprint / face / phone PIN).
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _msg = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    final ok = await context.read<AuthController>().unlock();
    if (!ok && mounted)
      setState(() => _msg = 'Could not verify. Tap Unlock to try again.');
  }

  Future<void> _signOut() async {
    final err = await context.read<AuthController>().signOut();
    if (err != null && mounted)
      setState(
        () => _msg = 'Saved punches are still waiting to be sent. Connect to the internet first.',
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 72,
                      height: 72,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'App locked',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Use your fingerprint, face or phone PIN.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.mute),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: _unlock, child: const Text('Unlock')),
                  TextButton(
                    onPressed: _signOut,
                    child: Text('Sign out', style: TextStyle(color: c.mute)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _msg,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.out, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
