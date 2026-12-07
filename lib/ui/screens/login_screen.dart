import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../state/auth_controller.dart';
import '../theme.dart';
import 'server_screen.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  int _step = 1;
  bool _busy = false;
  String _message = '';
  bool _bad = false;
  int _cool = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _email.text = context.read<AuthController>().email;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _say(String t, {bool bad = false}) => setState(() {
    _message = t;
    _bad = bad;
  });

  void _startCooldown([int n = 60]) {
    _timer?.cancel();
    setState(() => _cool = n);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cool--);
      if (_cool <= 0) t.cancel();
    });
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isEmpty) return _say('Enter your work email.', bad: true);
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().requestCode(email);
      if (!mounted) return;
      setState(() => _step = 2);
      _startCooldown();
      _say('We sent a 6-digit code to your email.');
    } on ApiException catch (e) {
      _say(e.message, bad: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _verify() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().verify(
        _email.text,
        _code.text.trim(),
      );
      // AuthController now reports signedIn and the app swaps this screen out.
    } on ApiException catch (e) {
      _say(e.message, bad: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _onCode(String raw) {
    final v = normalizeCode(raw);
    if (v != raw) {
      _code.value = TextEditingValue(
        text: v,
        selection: TextSelection.collapsed(offset: v.length),
      );
    }
    if (v.length == 6) _verify();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 72,
                      height: 72,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Staff',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sign in with your work email.',
                    style: TextStyle(color: c.mute),
                  ),
                  const SizedBox(height: 20),
                  if (_step == 1) ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: fieldDeco(context, label: 'Work email'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _send,
                      child: const Text('Send code'),
                    ),
                  ] else ...[
                    TextField(
                      controller: _code,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      onChanged: _onCode,
                      onSubmitted: (_) => _verify(),
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 6,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: fieldDeco(context, label: '6-digit code'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _verify,
                      child: const Text('Sign in'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () {
                            _timer?.cancel();
                            setState(() {
                              _step = 1;
                              _code.clear();
                              _cool = 0;
                            });
                            _say('');
                          },
                          child: const Text('Use a different email'),
                        ),
                        TextButton(
                          onPressed: _cool > 0 || _busy ? null : _send,
                          child: Text(
                            _cool > 0
                                ? 'Resend code in ${_cool}s'
                                : 'Resend code',
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ServerScreen(),
                              ),
                            ),
                      icon: const Icon(Icons.dns_outlined, size: 18),
                      label: Text(
                        'Server: ${context.read<AuthController>().server}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _bad ? c.out : c.mute,
                        fontWeight: _bad ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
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
