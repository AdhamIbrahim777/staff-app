import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../models/punch.dart';
import '../../state/feature_controllers.dart';
import '../../state/punch_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/list_row.dart';

class PunchScreen extends StatefulWidget {
  const PunchScreen({super.key});

  @override
  State<PunchScreen> createState() => _PunchScreenState();
}

class _PunchScreenState extends State<PunchScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _onPressed(PunchController p) async {
    final s = p.status;
    if (s != null && s.onLeave) {
      final l = s.leave!;
      final yes = await confirmDialog(
        context,
        title: 'Cancel your leave and go to work?',
        summary: '${l.leaveType} · ${l.range}',
        text: 'Your leave will be cancelled from today and you can punch in right away. Your office will be notified.',
        ok: 'Cancel leave & work',
        no: 'Stay on leave',
      );
      if (yes) await p.returnToWork();
      return;
    }
    await p.punch();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PunchController>();
    final c = context.colors;
    final s = p.status;
    final now = p.now;

    var workedSeconds = 0.0;
    if (s != null) {
      workedSeconds = s.workedMinutes * 60.0;
      if (s.punchedIn && s.since != null) {
        final d = now.difference(s.since!).inSeconds;
        workedSeconds += d < 0 ? 0 : d;
      }
    }

    final onLeave = s?.onLeave ?? false;
    final punchedIn = s?.punchedIn ?? false;
    final color = punchedIn ? c.out : (onLeave ? c.off : c.inColor);
    final label = punchedIn ? 'Punch Out' : (onLeave ? 'Day Off' : 'Punch In');

    String statusText = 'Not punched in';
    if (s != null) {
      if (punchedIn) {
        statusText =
            '${s.site.isNotEmpty ? 'Working at ${s.site}' : 'Working'} since ${s.since == null ? '' : fmtTime(s.since!)}';
      } else if (onLeave) {
        statusText = 'On leave · ${s.leave!.leaveType}';
      } else if (s.lastOut != null) {
        statusText = 'Punched out at ${fmtTime(s.lastOut!)}';
      }
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const SizedBox(height: 12),
            Text(
              fmtClock(now),
              style: const TextStyle(
                fontSize: 46,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              fmtLongDate(now),
              style: TextStyle(color: c.mute, fontSize: 16),
            ),
            const SizedBox(height: 28),
            Center(
              child: PunchButton(
                label: label,
                sub: onLeave ? 'On leave · tap to cancel it' : null,
                color: color,
                pulse: punchedIn,
                enabled: !p.busy,
                semanticLabel: onLeave
                    ? 'Day off, you are on approved leave. Double tap to cancel your leave and go to work.'
                    : label,
                onPressed: () => _onPressed(p),
              ),
            ),
            const SizedBox(height: 14),
            if (p.message != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  p.message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.messageBad ? c.out : c.mute,
                    fontWeight: p.messageBad
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            if (p.queue.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  children: [
                    Text(
                      '${p.queue.length} ${p.queue.length > 1 ? 'punches are' : 'punch is'} saved on this phone and will send when you are online.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.mute),
                    ),
                    TextButton(
                      onPressed: p.sync,
                      child: const Text('Send now'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 22),
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Status', style: TextStyle(color: c.mute)),
                        Text(
                          statusText,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Worked today', style: TextStyle(color: c.mute)),
                      Text(
                        fmtHours(workedSeconds),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 22,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (s != null) _ShiftCard(s),
            const _NextShiftCard(),
            if (s != null && s.sessions.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 18, bottom: 8),
                child: Text(
                  'Today',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              for (final x in s.sessions) _SessionRow(x),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard(this.s);
  final PunchStatus s;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget caption(String t) => Text(
      t.toUpperCase(),
      style: TextStyle(fontSize: 12, letterSpacing: .4, color: c.mute),
    );
    Widget big(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        t,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );

    if (!s.punchedIn && s.leave != null) {
      final l = s.leave!;
      return AppCard(
        leftAccent: c.off,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            caption('Approved leave'),
            big(l.leaveType),
            Text(l.range, style: TextStyle(color: c.mute)),
            const SizedBox(height: 8),
            Text(
              'Enjoy your day off. Need to work instead? Tap Day Off to cancel your leave.',
              style: TextStyle(color: c.mute, fontSize: 14),
            ),
          ],
        ),
      );
    }
    if (s.punchedIn) {
      return AppCard(
        borderColor: c.inColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            caption('You are working at'),
            big(s.site.isNotEmpty ? s.site : 'No scheduled shift'),
            Text(
              'Since ${s.since == null ? '' : fmtTime(s.since!)}',
              style: TextStyle(color: c.mute),
            ),
            if (s.site.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'No shift is scheduled for you right now, so this punch is marked for review.',
                  style: TextStyle(color: c.out, fontSize: 13),
                ),
              ),
          ],
        ),
      );
    }
    final sh = s.shift;
    if (sh != null) {
      final time = sh.from == null
          ? 'All day'
          : fmtHm(sh.from!) + (sh.to == null ? '' : ' – ${fmtHm(sh.to!)}');
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            caption('Your shift now'),
            big(sh.site.isNotEmpty ? sh.site : 'Scheduled shift'),
            Text(time, style: TextStyle(color: c.mute)),
            const SizedBox(height: 6),
            Text(
              'Punch In to start working here.',
              style: TextStyle(color: c.mute, fontSize: 14),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _NextShiftCard extends StatelessWidget {
  const _NextShiftCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = context.watch<ScheduleController>().shifts;
    final n = DateTime.now();
    final today = isoDate(n);
    final hhmm =
        '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
    final upcoming =
        list
            .where(
              (x) =>
                  x.date.compareTo(today) > 0 ||
                  (x.date == today &&
                      (x.end == null || x.end!.compareTo(hhmm) > 0)),
            )
            .toList()
          ..sort(
            (a, b) => ('${a.date}${a.start ?? ''}').compareTo(
              '${b.date}${b.start ?? ''}',
            ),
          );
    if (upcoming.isEmpty) return const SizedBox.shrink();
    final s = upcoming.first;
    final time = s.start == null
        ? 'All day'
        : fmtHm(s.start!) + (s.end == null ? '' : ' – ${fmtHm(s.end!)}');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NEXT SHIFT',
            style: TextStyle(fontSize: 12, letterSpacing: .4, color: c.mute),
          ),
          Text(
            dayLabel(s.date),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            time + (s.site.isNotEmpty ? ' · ${s.site}' : ''),
            style: TextStyle(color: c.mute),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(this.x);
  final WorkSession x;

  @override
  Widget build(BuildContext context) {
    final from = DateTime.tryParse(x.from);
    final to = x.to == null ? null : DateTime.tryParse(x.to!);
    final span =
        '${from == null ? '' : fmtTime(from)} – ${to == null ? 'now' : fmtTime(to)}';
    return ListRow(
      title: span,
      lines: [x.site.isNotEmpty ? x.site : 'No scheduled shift'],
      trailing: Text(
        to != null ? fmtHours(x.minutes * 60) : 'Working',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// The big round Punch button: brand ring, pulsing while the employee is punched in.
class PunchButton extends StatefulWidget {
  const PunchButton({
    super.key,
    required this.label,
    required this.color,
    required this.pulse,
    required this.enabled,
    required this.onPressed,
    required this.semanticLabel,
    this.sub,
  });

  final String label;
  final String? sub;
  final Color color;
  final bool pulse;
  final bool enabled;
  final VoidCallback onPressed;
  final String semanticLabel;

  @override
  State<PunchButton> createState() => _PunchButtonState();
}

class _PunchButtonState extends State<PunchButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  bool get _animate => widget.pulse && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PunchButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_animate) {
      if (!_ctl.isAnimating) _ctl.repeat();
    } else {
      _ctl.stop();
      _ctl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.enabled ? widget.onPressed : null,
      child: AnimatedBuilder(
        animation: _ctl,
        builder: (context, child) {
          final t = _ctl.value;
          return Opacity(
            opacity: widget.enabled ? 1 : .6,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [
                  if (_animate && t > 0)
                    BoxShadow(
                      color: widget.color.withAlpha(((1 - t) * 160).round()),
                      spreadRadius: 12 + 14 * t,
                    ),
                  BoxShadow(color: widget.color, spreadRadius: 12),
                  BoxShadow(color: c.bg, spreadRadius: 10),
                ],
              ),
              child: child,
            ),
          );
        },
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.enabled ? widget.onPressed : null,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SizedBox(
                        width: 150,
                        child: Text(
                          widget.sub!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xD9FFFFFF),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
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
