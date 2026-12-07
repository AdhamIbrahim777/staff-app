import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Lets the person type the server address (for example a Cloudflare tunnel URL).
/// Shown on first launch, and from the sign-in screen when the address changes.
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key, this.firstTime = false});

  /// True when there is no address yet (no back button).
  final bool firstTime;

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  late final TextEditingController _url = TextEditingController(
    text: AppConfig.isConfigured ? AppConfig.apiBaseUrl : '',
  );
  String _error = '';

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = AppConfig.normalizeServer(_url.text, allowHttp: kDebugMode);
    if (v == null) {
      setState(
        () => _error = kDebugMode
            ? 'Enter a valid address, e.g. https://your-name.trycloudflare.com'
            : 'Enter a valid https address, e.g. https://your-name.trycloudflare.com',
      );
      return;
    }
    final auth = context.read<AuthController>();
    final nav = Navigator.of(context);
    await auth.setServer(v);
    if (!widget.firstTime && nav.canPop()) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: widget.firstTime
          ? null
          : AppBar(title: const Text('Server address')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.firstTime) ...[
                    const Text(
                      'Connect to your server',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'Type the address of your staff server. If it changes '
                    '(for example a new Cloudflare tunnel link), come back here '
                    'from the sign-in screen and update it.',
                    style: TextStyle(color: c.mute),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _url,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    onChanged: (_) {
                      if (_error.isNotEmpty) setState(() => _error = '');
                    },
                    decoration: fieldDeco(
                      context,
                      label: 'Server address',
                      hint: 'https://your-name.trycloudflare.com',
                      error: _error.isNotEmpty,
                    ),
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error,
                      style: TextStyle(
                        color: c.out,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _save, child: const Text('Save')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
