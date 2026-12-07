import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/requests.dart';
import '../../state/feature_controllers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'request_form.dart';

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key, required this.active});
  final bool active;

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  final _scroll = ScrollController();
  RequestItem? _editing;
  int _gen = 0; // bump to reset the form
  String? _flashId;

  @override
  void didUpdateWidget(RequestsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) context.read<RequestsController>().load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_scroll.hasClients)
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
  }

  void _startEdit(RequestItem r) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _editing = r;
      _gen++;
    });
    _toTop();
  }

  void _endEdit() => setState(() {
    _editing = null;
    _gen++;
  });

  void _saved(String? id, bool wasEdit) {
    setState(() {
      _editing = null;
      _gen++;
      _flashId = id;
    });
    Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _flashId = null);
    });
  }

  Future<void> _cancel(RequestItem r) async {
    final yes = await confirmDialog(
      context,
      title: 'Cancel this request?',
      summary: '${r.title}\n${r.summary}',
      text: 'Your office will no longer see it. This cannot be undone.',
      ok: 'Cancel request',
      no: 'Keep request',
      danger: true,
    );
    if (!yes || !mounted) return;
    final rc = context.read<RequestsController>();
    try {
      await rc.cancel(r.id);
      if (_editing?.id == r.id) _endEdit();
      if (mounted) showToast(context, 'Request cancelled.', kind: ToastKind.ok);
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 409) await rc.load();
      if (mounted)
        showToast(
          context,
          e.offline
              ? 'No connection. Try again when you are online.'
              : e.message,
          kind: ToastKind.bad,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rc = context.watch<RequestsController>();
    final c = context.colors;
    final data = rc.data;
    final editing = _editing;
    return RefreshIndicator(
      onRefresh: rc.load,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          PageTitle(
            editing != null ? 'Edit request' : 'Requests',
            subtitle: editing != null
                ? 'Update the details below, then save your changes.'
                : null,
          ),
          if (editing == null && data?.balance != null)
            _BalanceCard(data!.balance!),
          if (editing != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.tint(c.inColor, .10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.inColor, width: 1.5),
              ),
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, color: c.inColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Editing ${editing.title}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(editing.summary, style: TextStyle(color: c.mute)),
                      ],
                    ),
                  ),
                  TextButton(onPressed: _endEdit, child: const Text('Cancel')),
                ],
              ),
            )
          else
            const SizedBox(height: 14),
          RequestForm(
            key: ValueKey('${editing?.id ?? 'new'}-$_gen'),
            data: data,
            leaveTypes: rc.leaveTypes,
            editing: editing,
            onSaved: _saved,
            onCancelEdit: _endEdit,
          ),
          const SizedBox(height: 24),
          if (data == null)
            EmptyBox(rc.error ?? 'Loading…')
          else if (data.items.isEmpty)
            const EmptyBox('No requests yet.')
          else
            for (final r in data.items)
              _RequestTile(
                r,
                editing: r.id == editing?.id,
                flash: r.id == _flashId,
                onEdit: () => _startEdit(r),
                onCancel: () => _cancel(r),
              ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.b);
  final LeaveBalance b;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (b.total == null) {
      return AppCard(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Leave balance',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'The office has not set your leave balance yet.',
              style: TextStyle(color: c.mute),
            ),
          ],
        ),
      );
    }
    final total = b.total!;
    final pct = total > 0 ? (b.used / total).clamp(0.0, 1.0) : 1.0;
    String days(int n) => n == 1 ? 'day' : 'days';
    return AppCard(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SmallCaps('Available leave days', color: c.mute),
                  Text(
                    '${b.available}',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: b.available <= 0 ? c.out : c.inColor,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SmallCaps('Total leave balance', color: c.mute),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$total',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: ' ${days(total)}',
                          style: TextStyle(
                            fontSize: 14,
                            color: c.mute,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '${b.used} of $total days used',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 8,
                backgroundColor: c.line,
                color: c.inColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${b.used} used${b.year != null ? ' in ${b.year}' : ''}${b.pending > 0 ? ' · ${b.pending} waiting for approval' : ''}',
            style: TextStyle(color: c.mute),
          ),
          if (b.resetsOn != null && b.daysLeft != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Resets to $total on ${b.resetsOn} (${b.daysLeft == 1 ? 'tomorrow' : 'in ${b.daysLeft} days'})',
                style: TextStyle(color: c.mute),
              ),
            ),
          if (b.over)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'You have used more than your balance.',
                style: TextStyle(color: c.out),
              ),
            ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile(
    this.r, {
    required this.editing,
    required this.flash,
    required this.onEdit,
    required this.onCancel,
  });
  final RequestItem r;
  final bool editing;
  final bool flash;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = <String>[
      r.summary,
      if (r.type == 'maintenance') r.maintenanceDetail,
      if (r.cert) 'Certificate attached',
      if (r.reason.isNotEmpty) r.reason,
      if (r.note.isNotEmpty) r.note,
      if (r.edited != null) 'Edited ${fmtWhen(r.edited)}',
    ];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: flash
            ? [BoxShadow(color: c.inColor.withAlpha(90), spreadRadius: 4)]
            : const [],
      ),
      child: AppCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(14),
        radius: 12,
        borderColor: editing ? c.inColor : c.line,
        borderWidth: editing ? 2 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      for (final l in lines)
                        Text(l, style: TextStyle(color: c.mute, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                StatusChip(r.status),
              ],
            ),
            if (r.isPending && r.id.isNotEmpty) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: c.line),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      color: c.inColor,
                      onTap: onEdit,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.close,
                      label: 'Cancel',
                      color: c.out,
                      onTap: onCancel,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 18),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      foregroundColor: color,
      side: BorderSide(color: color, width: 1.5),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  );
}
