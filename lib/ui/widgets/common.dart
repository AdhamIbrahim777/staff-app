import 'package:flutter/material.dart';

import '../theme.dart';

/// White (dark: green-black) rounded card with a hairline border.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    this.margin = const EdgeInsets.only(top: 12),
    this.borderColor,
    this.borderWidth = 1,
    this.color,
    this.onTap,
    this.radius = 14,
    this.leftAccent,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? borderColor;
  final double borderWidth;
  final Color? color;
  final VoidCallback? onTap;
  final double radius;
  final Color? leftAccent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: Material(
        color: color ?? c.card,
        shape: RoundedRectangleBorder(
          borderRadius: r,
          side: BorderSide(color: borderColor ?? c.line, width: borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: leftAccent == null
                ? null
                : BoxDecoration(
                    border: Border(
                      left: BorderSide(color: leftAccent!, width: 4),
                    ),
                  ),
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

class EmptyBox extends StatelessWidget {
  const EmptyBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: c.mute),
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.2,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(subtitle!, style: TextStyle(color: c.mute)),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class SmallCaps extends StatelessWidget {
  const SmallCaps(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: .6,
      color: color ?? context.colors.mute,
    ),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status; // pending | approved | denied | sent | seen

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (status) {
      'approved' || 'seen' => c.inColor,
      'denied' => c.out,
      _ => c.mute,
    };
    final label = switch (status) {
      'approved' => 'Approved',
      'denied' => 'Denied',
      'pending' => 'Pending',
      'seen' => 'Seen',
      'sent' => 'Sent',
      _ => status,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Round icon button with a tinted background (refresh, bell).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.spinning = false,
  });
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool spinning;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: spinning ? null : onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Colors.grey.withAlpha(40),
      fixedSize: const Size(44, 44),
    ),
    icon: spinning
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon, size: 22),
  );
}

enum ToastKind { info, ok, bad }

/// Feedback that is always on screen (a message under a form can be out of sight on a phone).
void showToast(
  BuildContext context,
  String text, {
  ToastKind kind = ToastKind.info,
}) {
  final c = context.colors;
  final bg = switch (kind) {
    ToastKind.ok => c.inColor,
    ToastKind.bad => c.out,
    ToastKind.info => const Color(0xFF2B3A32),
  };
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(text, textAlign: TextAlign.center),
      backgroundColor: bg,
      duration: Duration(milliseconds: kind == ToastKind.bad ? 6500 : 4200),
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? summary,
  required String text,
  required String ok,
  required String no,
  bool danger = false,
}) async {
  final c = context.colors;
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (summary != null && summary.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                summary,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          Text(text),
        ],
      ),
      actionsOverflowDirection: VerticalDirection.up,
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            backgroundColor: danger ? c.out : c.inColor,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return res ?? false;
}

/// Standard text-field look (filled, rounded, brand focus ring).
InputDecoration fieldDeco(
  BuildContext context, {
  String? label,
  String? hint,
  String? helper,
  bool error = false,
  Widget? suffix,
}) {
  final c = context.colors;
  OutlineInputBorder b(Color col, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: col, width: w),
  );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    helperMaxLines: 3,
    suffixIcon: suffix,
    filled: true,
    fillColor: c.card,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    enabledBorder: b(error ? c.out : c.line),
    focusedBorder: b(error ? c.out : c.inColor, 2),
    disabledBorder: b(c.line),
    border: b(c.line),
  );
}
