import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';
import 'common.dart';

typedef Choice = (String value, String label);

/// Tap-to-choose field that opens a bottom sheet (phone friendly, version independent).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.enabled = true,
    this.error = false,
    this.helper,
  });

  final String label;
  final String? value;
  final List<Choice> options;
  final ValueChanged<String> onChanged;
  final String? hint;
  final bool enabled;
  final bool error;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = options
        .where((o) => o.$1 == value)
        .map((o) => o.$2)
        .firstOrNull;
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !enabled ? null : () => _open(context),
        child: InputDecorator(
          isEmpty: current == null,
          decoration: fieldDeco(
            context,
            label: label,
            hint: hint,
            helper: helper,
            error: error,
            suffix: Icon(Icons.expand_more, color: c.mute),
          ).copyWith(enabled: enabled),
          child: Text(
            current ?? '',
            style: TextStyle(fontSize: 16, color: enabled ? c.ink : c.mute),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final c = context.colors;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final o in options)
                ListTile(
                  title: Text(o.$2),
                  trailing: o.$1 == value
                      ? Icon(Icons.check, color: c.inColor)
                      : null,
                  selected: o.$1 == value,
                  selectedColor: c.inColor,
                  onTap: () => Navigator.pop(ctx, o.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }
}

final _dateFmt = DateFormat('EEE, d MMM yyyy');

/// Tap-to-pick date field.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.error = false,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        var initial = value ?? DateTime.now();
        if (initial.isBefore(firstDate)) initial = firstDate;
        if (initial.isAfter(lastDate)) initial = lastDate;
        final d = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: firstDate,
          lastDate: lastDate,
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: fieldDeco(
          context,
          label: label,
          error: error,
          suffix: value != null && onClear != null
              ? IconButton(
                  icon: Icon(Icons.close, color: c.mute, size: 20),
                  tooltip: 'Clear',
                  onPressed: onClear,
                )
              : Icon(Icons.calendar_today_outlined, color: c.mute, size: 20),
        ),
        child: Text(
          value == null ? '' : _dateFmt.format(value!),
          style: const TextStyle(fontSize: 16),
        ),
      ),
    );
  }
}
