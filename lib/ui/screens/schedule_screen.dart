import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../state/feature_controllers.dart';
import '../widgets/common.dart';
import '../widgets/list_row.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.active});
  final bool active;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  @override
  void didUpdateWidget(ScheduleScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) context.read<ScheduleController>().load();
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.watch<ScheduleController>();
    final today = isoDate(DateTime.now());
    return RefreshIndicator(
      onRefresh: sc.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const PageTitle('My schedule', subtitle: 'Your upcoming shifts.'),
          if (sc.shifts.isEmpty)
            EmptyBox(
              sc.loaded
                  ? 'No shifts scheduled yet. Your manager adds them for you.'
                  : 'Loading…',
            )
          else
            for (final s in sc.shifts)
              ListRow(
                title: dayLabel(s.date),
                lines: [
                  if (s.site.isNotEmpty) s.site,
                  if (s.team.isNotEmpty) 'Team: ${s.team}',
                ],
                highlight: s.date == today,
                trailing: Text(
                  s.start == null
                      ? 'All day'
                      : fmtHm(s.start!) +
                            (s.end == null ? '' : ' – ${fmtHm(s.end!)}'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
        ],
      ),
    );
  }
}
