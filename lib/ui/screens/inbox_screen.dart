import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/formatters.dart';
import '../../data/device_services.dart';
import '../../models/misc.dart';
import '../../state/feature_controllers.dart';
import '../navigation.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/list_row.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key, required this.active});
  final bool active;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  bool _received = true;
  bool _spin = false;

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) context.read<InboxController>().load();
  }

  Future<void> _refresh() async {
    setState(() => _spin = true);
    await context.read<InboxController>().load();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (mounted) setState(() => _spin = false);
  }

  Future<void> _compose({String? subject}) async {
    final sent = await pushWithSession<bool>(
      context,
      ComposeScreen(subject: subject),
    );
    if (sent == true && mounted) {
      setState(() => _received = false);
      showToast(context, 'Message sent to the office.', kind: ToastKind.ok);
    }
  }

  Future<void> _read(InboxMessage m) async {
    final reply = await pushWithSession<bool>(
      context,
      ReadMessageScreen(message: m),
    );
    if (reply == true && mounted) {
      final sj = m.subject.isEmpty ? 'your message' : m.subject;
      await _compose(
        subject: RegExp(r'^re:', caseSensitive: false).hasMatch(sj)
            ? sj
            : _clip('Re: $sj', AppConfig.subjectMax),
      );
    }
  }

  String _clip(String s, int n) => s.length > n ? s.substring(0, n) : s;

  @override
  Widget build(BuildContext context) {
    final ic = context.watch<InboxController>();
    final c = context.colors;
    final list = ic.data.items.where((m) => m.received == _received).toList();
    return RefreshIndicator(
      onRefresh: ic.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          PageTitle(
            'Inbox',
            subtitle: 'Messages between you and the office.',
            trailing: RoundIconButton(
              icon: Icons.refresh,
              tooltip: 'Refresh',
              spinning: _spin,
              onPressed: _refresh,
            ),
          ),
          FilledButton(
            onPressed: () => _compose(),
            child: const Text('New message'),
          ),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            segments: [
              ButtonSegment(
                value: true,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Received'),
                    if (ic.unread > 0) ...[
                      const SizedBox(width: 8),
                      Badge(
                        label: Text(ic.unread > 99 ? '99+' : '${ic.unread}'),
                        backgroundColor: c.out,
                        textColor: Colors.white,
                      ),
                    ],
                  ],
                ),
              ),
              const ButtonSegment(value: false, label: Text('Sent')),
            ],
            selected: {_received},
            onSelectionChanged: (s) => setState(() => _received = s.first),
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            EmptyBox(
              ic.error ??
                  (_received
                      ? 'No messages from the office yet.'
                      : 'You have not sent any messages yet.'),
            )
          else
            for (final m in list) _row(m),
        ],
      ),
    );
  }

  Widget _row(InboxMessage m) {
    final preview = m.preview.isNotEmpty
        ? m.preview
        : (m.photo ? 'Photo attached' : '');
    return ListRow(
      tint: m.unread,
      onTap: () => _read(m),
      leading: IconBubble(
        m.received ? Icons.mail_outline : Icons.send_outlined,
      ),
      title: m.title,
      lines: [
        if (preview.isNotEmpty)
          preview +
              (!m.received && m.photo && m.body.isNotEmpty
                  ? ' · Photo attached'
                  : ''),
        m.received
            ? '${m.from.isEmpty ? 'Office' : m.from} · ${fmtWhen(m.at)}'
            : fmtWhen(m.at),
      ],
      trailing: m.received
          ? null
          : StatusChip(m.status == 'seen' ? 'seen' : 'sent'),
    );
  }
}

/// Pops with `true` when the person taps Reply.
class ReadMessageScreen extends StatefulWidget {
  const ReadMessageScreen({super.key, required this.message});
  final InboxMessage message;

  @override
  State<ReadMessageScreen> createState() => _ReadMessageScreenState();
}

class _ReadMessageScreenState extends State<ReadMessageScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.message.received && widget.message.unread) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final inbox = context.read<InboxController>();
        final notifs = context.read<NotificationsController>();
        inbox.markRead(widget.message);
        final ref = 'msg|${widget.message.id}';
        if (notifs.data.items.any((n) => n.id == ref && !n.read))
          notifs.act('read', ids: [ref]);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final c = context.colors;
    final meta =
        '${m.received ? 'From ${m.from.isEmpty ? 'Office' : m.from}' : 'Sent by you'} · ${fmtWhen(m.at)}${!m.received ? ' · ${m.status == 'seen' ? 'Seen by the office' : 'Sent'}' : ''}';
    final text =
        m.text +
        (m.photo
            ? '${m.text.isNotEmpty ? '\n\n' : ''}A photo was attached.'
            : '');
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            m.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(meta, style: TextStyle(color: c.mute, fontSize: 14)),
          const SizedBox(height: 14),
          AppCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: SelectableText(
                text,
                style: const TextStyle(height: 1.5, fontSize: 16),
              ),
            ),
          ),
          if (m.received) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reply'),
            ),
          ],
        ],
      ),
    );
  }
}

/// New message / reply. Pops with `true` once the message was sent.
class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, this.subject});
  final String? subject;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  late final _subject = TextEditingController(text: widget.subject ?? '');
  final _body = TextEditingController();
  PickedPhoto? _photo;
  bool _badSubject = false;
  bool _badBody = false;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    showToast(context, 'Preparing your photo…');
    try {
      final p = await context.read<PhotoService>().pick(source);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (p != null) setState(() => _photo = p);
    } on PhotoTooLarge catch (e) {
      if (mounted) showToast(context, e.toString(), kind: ToastKind.bad);
    } catch (_) {
      if (mounted)
        showToast(
          context,
          'This file is not a photo that can be attached. Please choose another one.',
          kind: ToastKind.bad,
        );
    }
  }

  Future<void> _send() async {
    final a = _subject.text.trim().isEmpty, b = _body.text.trim().isEmpty;
    setState(() {
      _badSubject = a;
      _badBody = b;
    });
    if (a || b)
      return showToast(
        context,
        'Write a subject and a message before sending.',
        kind: ToastKind.bad,
      );
    setState(() => _busy = true);
    try {
      await context.read<InboxController>().send(
        subject: _subject.text.trim(),
        body: _body.text.trim(),
        image: _photo?.dataUrl,
        thumb: _photo == null || _photo!.thumb.isEmpty ? null : _photo!.thumb,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        showToast(
          context,
          e.offline
              ? 'No connection. Your message is still here: send it when you are online.'
              : e.message,
          kind: ToastKind.bad,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reply = (widget.subject ?? '').isNotEmpty;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            reply ? 'Reply' : 'New message',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _subject,
            maxLength: AppConfig.subjectMax,
            buildCounter: (
              _, {
              required currentLength,
              required isFocused,
              maxLength,
            }) => null,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _badSubject = false),
            decoration: fieldDeco(
              context,
              label: 'Subject',
              hint: 'e.g. Fuel receipt',
              error: _badSubject,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _body,
            maxLength: AppConfig.messageMax,
            minLines: 6,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            autofocus: reply,
            onChanged: (_) => setState(() => _badBody = false),
            decoration: fieldDeco(
              context,
              label: 'Message',
              hint: 'Write your message to the office',
              error: _badBody,
            ),
          ),
          const SizedBox(height: 6),
          if (_photo == null)
            OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: Icon(Icons.photo_camera_outlined, color: c.inColor),
              label: const Text('Attach a photo (optional)'),
            )
          else
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _photo!.bytes,
                      height: 240,
                      fit: BoxFit.contain,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _photo = null),
                    child: const Text('Remove photo'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _send,
            child: Text(_busy ? 'Sending…' : 'Send message'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
