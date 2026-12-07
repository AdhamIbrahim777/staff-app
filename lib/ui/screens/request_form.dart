import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/calc.dart';
import '../../core/formatters.dart';
import '../../data/device_services.dart';
import '../../models/requests.dart';
import '../../state/feature_controllers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pickers.dart';

const _otherMaint = '__other';

/// Create a request (leave / advance / maintenance) or edit a pending one in place.
/// Give it a new [Key] to reset it.
class RequestForm extends StatefulWidget {
  const RequestForm({
    super.key,
    required this.data,
    required this.leaveTypes,
    this.editing,
    required this.onSaved,
    required this.onCancelEdit,
  });

  final RequestsData? data;
  final List<String> leaveTypes;
  final RequestItem? editing;
  final void Function(String? id, bool wasEdit) onSaved;
  final VoidCallback onCancelEdit;

  @override
  State<RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<RequestForm> {
  String _type = 'vacation';
  String? _leaveType;
  DateTime? _from, _to;
  String _advType = 'Advance salary';
  final _amount = TextEditingController();
  final _months = TextEditingController();
  String? _mType;
  final _mOther = TextEditingController();
  final _km = TextEditingController();
  DateTime? _mDate, _mNext;
  final _cost = TextEditingController();
  final _reason = TextEditingController();
  PickedPhoto? _photo;
  bool _busy = false;
  late String _orig;

  late final DateTime _today = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  RequestItem? get _edit => widget.editing;
  bool get _isSick =>
      RegExp('sick', caseSensitive: false).hasMatch(_leaveType ?? '');
  List<String> get _leaveTypes {
    final l = [...widget.leaveTypes];
    if (_leaveType != null && _leaveType!.isNotEmpty && !l.contains(_leaveType))
      l.add(_leaveType!);
    return l;
  }

  @override
  void initState() {
    super.initState();
    final r = _edit;
    if (r != null) {
      _type = r.type == 'sick' ? 'vacation' : r.type;
      _reason.text = r.reason;
      if (_type == 'advance') {
        _advType = r.advType.isEmpty ? 'Advance salary' : r.advType;
        _amount.text = r.amount;
        _months.text = r.months;
      } else if (_type == 'maintenance') {
        final known = widget.data?.maintenanceTypes.contains(r.mType) ?? false;
        _mType = known ? r.mType : _otherMaint;
        if (!known) _mOther.text = r.mType;
        _km.text = r.km;
        _mDate = DateTime.tryParse(dmyToIso(r.date));
        _cost.text = r.cost;
        _mNext = r.next.isEmpty ? null : DateTime.tryParse(dmyToIso(r.next));
      } else {
        _leaveType = r.leaveType.isNotEmpty
            ? r.leaveType
            : (r.type == 'sick' ? 'Sick Leave' : null);
        _from = DateTime.tryParse(dmyToIso(r.from));
        _to = DateTime.tryParse(dmyToIso(r.to));
      }
    }
    _orig = _snap();
  }

  @override
  void dispose() {
    for (final c in [_amount, _months, _mOther, _km, _cost, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  String _snap() => [
    _type,
    _leaveType,
    _from?.toIso8601String(),
    _to?.toIso8601String(),
    _reason.text.trim(),
    _advType,
    _amount.text,
    _months.text,
    _mType,
    _mOther.text,
    _km.text,
    _mDate?.toIso8601String(),
    _cost.text,
    _mNext?.toIso8601String(),
  ].join('|');

  void _bad(String t) => showToast(context, t, kind: ToastKind.bad);

  /// Validates the form. Returns the request body, or null after showing the reason.
  Map<String, dynamic>? _build() {
    final body = <String, dynamic>{
      'type': _type,
      'reason': _reason.text.trim(),
    };
    if (_type == 'maintenance') {
      if (widget.data?.vehicle == null) {
        _bad(
          "No vehicle is assigned to your team yet. Ask the office to add your team's vehicle.",
        );
        return null;
      }
      if (_mType == null) return _fail('Choose what was done.');
      body['mType'] = _mType;
      if (_mType == _otherMaint) {
        body['mOther'] = _mOther.text.trim();
        if ((body['mOther'] as String).isEmpty)
          return _fail('Write what was done.');
      }
      if (_mType == 'Oil change') {
        final km = _km.text.replaceAll(RegExp(r'[,\s]'), '');
        if (!RegExp(r'^\d+$').hasMatch(km))
          return _fail('Enter the kilos (km) for the oil change.');
        body['km'] = km;
      }
      if (_mDate == null) return _fail('Select the maintenance date.');
      body['date'] = isoDate(_mDate!);
      final cost = _cost.text.replaceAll(RegExp(r'[,\s]'), '');
      if (cost.isNotEmpty && !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cost))
        return _fail('Cost must be a number.');
      body['cost'] = cost;
      body['next'] = _mNext == null ? '' : isoDate(_mNext!);
      if (_mNext != null && _mNext!.isBefore(_mDate!))
        return _fail('Next due date cannot be before the maintenance date.');
    } else if (_type == 'vacation') {
      if (_leaveType == null || _leaveType!.isEmpty)
        return _fail('Choose the leave type.');
      body['leaveType'] = _leaveType;
      if (_from == null || _to == null || _to!.isBefore(_from!))
        return _fail('Choose valid leave dates.');
      body['from'] = isoDate(_from!);
      body['to'] = isoDate(_to!);
      final clash = (widget.data?.items ?? []).any((r) {
        if (r.type != 'vacation' && r.type != 'sick') return false;
        if (r.status == 'denied' || r.id == _edit?.id) return false;
        final a = dmyToIso(r.from), b = dmyToIso(r.to.isEmpty ? r.from : r.to);
        return a.compareTo(body['to']) <= 0 &&
            (body['from'] as String).compareTo(b) <= 0;
      });
      if (clash)
        return _fail(
          'You already requested leave for these dates. Please choose different dates.',
        );
    } else {
      body['amount'] = _amount.text.trim();
      body['advType'] = _advType;
      if (!((double.tryParse(body['amount']) ?? 0) > 0))
        return _fail('Enter the amount you need.');
      final loan = _advType == 'Employee loan';
      final per = loan ? loanMonthly(_amount.text, _months.text) : null;
      if (loan && per == null)
        return _fail('Enter the number of months (1 to 120).');
      body['months'] = _months.text.trim();
      body['deduction'] = per ?? '';
    }
    return body;
  }

  Map<String, dynamic>? _fail(String t) {
    _bad(t);
    return null;
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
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
    try {
      final p = await context.read<PhotoService>().pick(source);
      if (p != null && mounted) setState(() => _photo = p);
    } on PhotoTooLarge catch (e) {
      if (mounted) _bad(e.toString());
    } catch (_) {
      if (mounted)
        _bad(
          'This file is not a photo that can be attached. Please choose another one.',
        );
    }
  }

  Future<void> _submit() async {
    final body = _build();
    if (body == null) return;
    if (_edit != null && _snap() == _orig && _photo == null) {
      return showToast(context, 'You have not changed anything yet.');
    }
    if (_type == 'vacation' && _isSick && _photo != null)
      body['cert'] = _photo!.dataUrl;

    final wasEdit = _edit != null;
    setState(() => _busy = true);
    try {
      final id = await context.read<RequestsController>().save(
        body,
        id: _edit?.id,
      );
      if (!mounted) return;
      showToast(
        context,
        wasEdit
            ? 'Request updated. It is still waiting for a decision.'
            : 'Request sent. You will see the decision here.',
        kind: ToastKind.ok,
      );
      widget.onSaved(id, wasEdit);
      return;
    } on ApiException catch (e) {
      if (mounted) {
        if (wasEdit && (e.status == 404 || e.status == 409)) {
          context.read<RequestsController>().load();
          widget.onCancelEdit();
        }
        _bad(
          e.offline
              ? 'No connection. Try again when you are online.'
              : e.message,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _gap([double h = 14]) => SizedBox(height: h);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final editing = _edit != null;
    final data = widget.data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerField(
          label: 'Request',
          value: _type,
          enabled: !editing,
          options: const [
            ('vacation', 'Vacation'),
            ('advance', 'Advance'),
            ('maintenance', 'Maintenance'),
          ],
          onChanged: (v) => setState(() => _type = v),
        ),
        _gap(),
        if (_type == 'vacation') ..._vacation(c),
        if (_type == 'advance') ..._advance(c),
        if (_type == 'maintenance') ..._maintenance(c, data),
        TextField(
          controller: _reason,
          textCapitalization: TextCapitalization.sentences,
          decoration: fieldDeco(context, label: 'Reason (optional)'),
        ),
        _gap(16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? (editing ? 'Saving…' : 'Sending…')
                : (editing ? 'Save changes' : 'Send request'),
          ),
        ),
        if (editing) ...[
          _gap(10),
          OutlinedButton(
            onPressed: _busy ? null : widget.onCancelEdit,
            child: const Text('Cancel editing'),
          ),
        ],
      ],
    );
  }

  // ---- vacation ----
  List<Widget> _vacation(AppColors c) {
    final first = _from != null && _from!.isBefore(_today) ? _from! : _today;
    final last = DateTime(_today.year + 3, 12, 31);
    final days = (_from != null && _to != null && !_to!.isBefore(_from!))
        ? _to!.difference(_from!).inDays + 1
        : 0;
    final bal = widget.data?.balance;
    var daysText = days > 0 ? '$days day(s) requested' : '';
    var over = false;
    if (days > 0 &&
        bal != null &&
        bal.total != null &&
        bal.types.contains(_leaveType)) {
      daysText += ' · ${bal.available} available';
      if (days > bal.available) {
        daysText += '. This is more than your available days.';
        over = true;
      }
    }
    return [
      PickerField(
        label: 'Leave Type',
        hint: 'Select leave type',
        value: _leaveType,
        options: [for (final t in _leaveTypes) (t, t)],
        onChanged: (v) => setState(() => _leaveType = v),
      ),
      _gap(),
      DateField(
        label: 'From',
        value: _from,
        firstDate: first,
        lastDate: last,
        onChanged: (d) => setState(() {
          _from = d;
          if (_to != null && _to!.isBefore(d)) _to = null;
        }),
      ),
      _gap(),
      DateField(
        label: 'To',
        value: _to,
        firstDate: _from ?? _today,
        lastDate: last,
        onChanged: (d) => setState(() => _to = d),
      ),
      if (daysText.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(daysText, style: TextStyle(color: over ? c.out : c.mute)),
        ),
      if (_isSick) ...[
        _gap(),
        if (_photo == null)
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickPhoto,
            icon: Icon(Icons.photo_camera_outlined, color: c.inColor),
            label: const Text('Medical certificate (photo, optional)'),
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
                    height: 180,
                    fit: BoxFit.contain,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _photo = null),
                  child: const Text('Remove photo'),
                ),
              ],
            ),
          ),
        if (_edit != null && _edit!.cert && _photo == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'A certificate is already attached. Choose a new photo only if you want to replace it.',
              style: TextStyle(color: c.mute, fontSize: 13),
            ),
          ),
      ],
      _gap(),
    ];
  }

  // ---- advance ----
  List<Widget> _advance(AppColors c) {
    final loan = _advType == 'Employee loan';
    final per = loan ? (loanMonthly(_amount.text, _months.text) ?? '') : '';
    return [
      PickerField(
        label: 'Advance type',
        value: _advType,
        options: const [
          ('Advance salary', 'Advance salary'),
          ('Employee loan', 'Employee loan'),
        ],
        onChanged: (v) => setState(() => _advType = v),
      ),
      _gap(),
      TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: fieldDeco(context, label: 'Amount (ريال)'),
      ),
      _gap(),
      if (loan) ...[
        TextField(
          controller: _months,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: fieldDeco(context, label: 'Number of months'),
        ),
        _gap(),
        InputDecorator(
          isEmpty: per.isEmpty,
          decoration: fieldDeco(
            context,
            label: 'Monthly deduction (ريال)',
            hint: 'Calculated automatically',
            helper: 'Calculated automatically: amount ÷ number of months.',
          ),
          child: Text(per, style: const TextStyle(fontSize: 16)),
        ),
        _gap(),
      ],
    ];
  }

  // ---- maintenance ----
  List<Widget> _maintenance(AppColors c, RequestsData? data) {
    final v = data?.vehicle;
    final types = data?.maintenanceTypes ?? const <String>[];
    final firstDate = DateTime(_today.year - 2, _today.month, _today.day);
    return [
      InputDecorator(
        isEmpty: false,
        decoration: fieldDeco(
          context,
          label: 'Vehicle',
          helper: v == null
              ? "Ask the office to add your team's vehicle before you send a maintenance record."
              : "Your team's vehicle. It is filled in automatically and cannot be changed.",
        ).copyWith(enabled: false),
        child: Text(
          v?.label ?? 'No vehicle is assigned to your team',
          style: TextStyle(fontSize: 16, color: c.mute),
        ),
      ),
      _gap(),
      PickerField(
        label: 'Maintenance',
        hint: 'What was done',
        value: _mType,
        options: [
          for (final t in types) (t, t),
          (_otherMaint, 'Other (write it)'),
        ],
        onChanged: (x) => setState(() => _mType = x),
      ),
      if (_mType == _otherMaint) ...[
        _gap(10),
        TextField(
          controller: _mOther,
          maxLength: 120,
          decoration: fieldDeco(
            context,
            label: 'What was done (other)',
            hint: 'Write what was done',
          ),
        ),
      ],
      if (_mType == 'Oil change') ...[
        _gap(),
        TextField(
          controller: _km,
          keyboardType: TextInputType.number,
          decoration: fieldDeco(
            context,
            label: 'Kilos (km)',
            hint: 'Kilometres at the oil change',
          ),
        ),
      ],
      _gap(),
      DateField(
        label: 'Date',
        value: _mDate,
        firstDate: firstDate,
        lastDate: _today,
        onChanged: (d) => setState(() {
          _mDate = d;
          if (_mNext != null && _mNext!.isBefore(d)) _mNext = null;
        }),
      ),
      _gap(),
      TextField(
        controller: _cost,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: fieldDeco(context, label: 'Cost (optional)', hint: '0.00'),
      ),
      _gap(),
      DateField(
        label: 'Next due (optional)',
        value: _mNext,
        firstDate: _mDate ?? firstDate,
        lastDate: DateTime(_today.year + 5, 12, 31),
        onChanged: (d) => setState(() => _mNext = d),
        onClear: () => setState(() => _mNext = null),
      ),
      _gap(),
    ];
  }
}
