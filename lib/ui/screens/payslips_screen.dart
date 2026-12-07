import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../models/misc.dart';
import '../../state/feature_controllers.dart';
import '../theme.dart';
import '../widgets/common.dart';

class PayslipsScreen extends StatefulWidget {
  const PayslipsScreen({super.key, required this.active});
  final bool active;

  @override
  State<PayslipsScreen> createState() => _PayslipsScreenState();
}

class _PayslipsScreenState extends State<PayslipsScreen> {
  @override
  void didUpdateWidget(PayslipsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) context.read<PayslipsController>().load();
  }

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PayslipsController>();
    return RefreshIndicator(
      onRefresh: pc.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const PageTitle('Payslips', subtitle: 'Your monthly salary slips.'),
          if (pc.items.isEmpty)
            EmptyBox(
              pc.loaded
                  ? 'No payslips yet. They appear here when the accountant issues them.'
                  : 'Loading…',
            )
          else
            for (var i = 0; i < pc.items.length; i++)
              _SlipCard(pc.items[i], open: i == 0),
        ],
      ),
    );
  }
}

class _SlipCard extends StatelessWidget {
  const _SlipCard(this.p, {required this.open});
  final Payslip p;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('slip-${p.id}'),
          initiallyExpanded: open,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.month} ${p.year}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${p.code.isNotEmpty ? '${p.code} · ' : ''}Salary slip',
                      style: TextStyle(fontSize: 13, color: c.mute),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'NET PAYABLE',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: .4,
                      color: c.mute,
                    ),
                  ),
                  Text(
                    fmtMoney(p.payable),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: c.inColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          children: _body(context),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final c = context.colors;
    final earned = p.net + p.overtime;
    final ded = <Widget>[
      if (p.resident != 0)
        _Line('Resident allowance', p.resident, negative: true),
      if (p.accommodation != 0)
        _Line('Accommodation allowance', p.accommodation, negative: true),
      for (final a in p.advances) ...[
        _Line('Advance', a.amount, note: a.name, negative: true),
        if (a.total > 0) _AdvanceProgress(a),
      ],
      for (final o in p.other) _Line(o.name, o.amount, negative: true),
    ];
    return [
      Divider(color: c.line, height: 1),
      _Heading('Earnings', 'الاستحقاقات'),
      _Line('Net salary', p.net),
      if (p.overtime != 0) _Line('Overtime', p.overtime),
      _Line('Total earnings', earned, bold: true),
      _Heading('Deductions', 'الخصومات'),
      if (ded.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Text(
              'No deductions this month',
              style: TextStyle(color: c.mute),
            ),
          ),
        )
      else
        ...ded,
      _Line('Total deductions', p.totalDeductions, bold: true),
      Container(
        margin: const EdgeInsets.only(top: 18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: c.tint(c.inColor, .12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Color.alphaBlend(c.inColor.withAlpha(100), c.line),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Net payable',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    'صافي المستحق',
                    style: TextStyle(fontSize: 12, color: c.mute),
                  ),
                ),
              ],
            ),
            Text(
              fmtMoney(p.payable),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: c.inColor,
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.en, this.ar);
  final String en;
  final String ar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SmallCaps(en),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Text(
            ar,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.colors.mute,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(
    this.label,
    this.amount, {
    this.note,
    this.bold = false,
    this.negative = false,
  });
  final String label;
  final double amount;
  final String? note;
  final bool bold;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(0, 10, 0, bold ? 2 : 10),
      decoration: BoxDecoration(
        border: bold ? null : Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                if (note != null && note!.isNotEmpty)
                  Text(note!, style: TextStyle(fontSize: 12, color: c.mute)),
              ],
            ),
          ),
          Text(
            '${negative ? '− ' : ''}${fmtMoney(amount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: negative ? c.out : c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdvanceProgress extends StatelessWidget {
  const _AdvanceProgress(this.a);
  final SlipLine a;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final left = a.remaining;
    final pct = a.total > 0
        ? ((a.total - left) / a.total).clamp(0.0, 1.0)
        : 0.0;
    return Container(
      padding: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            left > 0
                ? 'Remaining ${fmtMoney(left)} of ${fmtMoney(a.total)}'
                : 'Fully repaid · total ${fmtMoney(a.total)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: c.line,
              color: c.inColor,
            ),
          ),
        ],
      ),
    );
  }
}
