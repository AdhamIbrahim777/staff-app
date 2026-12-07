import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

/// A bordered row: optional leading icon, bold title, muted lines, trailing widget.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.lines = const [],
    this.trailing,
    this.leading,
    this.highlight = false,
    this.tint = false,
    this.onTap,
  });

  final String title;
  final List<String> lines;
  final Widget? trailing;
  final Widget? leading;
  final bool highlight; // 2px brand border (today / being edited)
  final bool tint; // unread background
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      radius: 12,
      borderColor: highlight || tint ? c.inColor : c.line,
      borderWidth: highlight ? 2 : 1,
      color: tint ? c.tint(c.inColor, .07) : null,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null)
            Padding(padding: const EdgeInsets.only(right: 12), child: leading),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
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
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(left: 12), child: trailing),
        ],
      ),
    );
  }
}

class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final col = color ?? c.inColor;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.tint(col, .14),
      ),
      child: Icon(icon, size: 20, color: col),
    );
  }
}
