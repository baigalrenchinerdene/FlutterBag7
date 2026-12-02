import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

/// Owner edits the salon profile, opening hours, bank details and days off.
class OwnerSalonScreen extends StatefulWidget {
  final Salon salon;
  final Future<void> Function() onSaved;
  const OwnerSalonScreen({super.key, required this.salon, required this.onSaved});

  @override
  State<OwnerSalonScreen> createState() => _OwnerSalonScreenState();
}

class _OwnerSalonScreenState extends State<OwnerSalonScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.salon.name);
  late final _phone = TextEditingController(text: widget.salon.phone);
  late final _district = TextEditingController(text: widget.salon.district);
  late final _address = TextEditingController(text: widget.salon.address);
  late final _description = TextEditingController(text: widget.salon.description);
  late final _bankName = TextEditingController(text: widget.salon.bankName);
  late final _bankAccName = TextEditingController(text: widget.salon.bankAccountName);
  late final _bankAccNumber = TextEditingController(text: widget.salon.bankAccountNumber);
  late TimeOfDay _open = widget.salon.open;
  late TimeOfDay _close = widget.salon.close;
  Uint8List? _photo;
  bool _saving = false;

  List<DateTime> _daysOff = [];
  bool _loadingDays = true;

  @override
  void initState() {
    super.initState();
    _loadDays();
  }

  @override
  void dispose() {
    for (final c in [
      _name, _phone, _district, _address, _description, _bankName, _bankAccName, _bankAccNumber
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDays() async {
    try {
      final d = await Api.daysOff(widget.salon.id);
      if (mounted) {
        setState(() {
          _daysOff = d;
          _loadingDays = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingDays = false);
        showSnack(context, errorText(context, e));
      }
    }
  }

  Future<void> _addDayOff() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null) return;
    try {
      await Api.addDayOff(widget.salon.id, d);
      await _loadDays();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  Future<void> _removeDayOff(DateTime d) async {
    try {
      await Api.removeDayOff(widget.salon.id, d);
      await _loadDays();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  Future<void> _pickTime(bool isOpen) async {
    final t = await showTimePicker(
      context: context,
      initialTime: isOpen ? _open : _close,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    setState(() {
      if (isOpen) {
        _open = t;
      } else {
        _close = t;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_close.hour * 60 + _close.minute <= _open.hour * 60 + _open.minute) {
      showSnack(context, context.tr('err_hours'));
      return;
    }
    setState(() => _saving = true);
    try {
      String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
      var photoUrl = widget.salon.photoUrl;
      if (_photo != null) photoUrl = await Api.uploadPhoto(_photo!, 'storefront');
      await Api.updateSalon(widget.salon.id, {
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'district': opt(_district),
        'address': _address.text.trim(),
        'description': opt(_description),
        'storefront_photo_url': photoUrl,
        'open_time': timeToDb(_open),
        'close_time': timeToDb(_close),
        'bank_name': opt(_bankName),
        'bank_account_name': opt(_bankAccName),
        'bank_account_number': opt(_bankAccNumber),
      });
      await widget.onSaved();
      if (mounted) showSnack(context, context.tr('saved'));
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PhotoPickerField(
            label: context.tr('storefront_photo'),
            initialUrl: widget.salon.photoUrl,
            onChanged: (b) => _photo = b,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: context.tr('salon_name')),
            validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: context.tr('salon_phone')),
            validator: (v) =>
                (v == null || v.trim().length < 8) ? context.tr('invalid_phone') : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _district,
            decoration: InputDecoration(labelText: context.tr('district')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            decoration: InputDecoration(labelText: context.tr('address')),
            validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            maxLines: 3,
            decoration: InputDecoration(labelText: context.tr('description')),
          ),
          const SizedBox(height: 16),
          Text(context.tr('opening_hours'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(true),
                icon: const Icon(Icons.wb_sunny_outlined),
                label: Text('${context.tr('opens')} ${timeLabel(_open)}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(false),
                icon: const Icon(Icons.nightlight_outlined),
                label: Text('${context.tr('closes')} ${timeLabel(_close)}'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Text(context.tr('bank_details'), style: theme.textTheme.titleSmall),
          Text(context.tr('bank_details_hint'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          TextFormField(
            controller: _bankName,
            decoration: InputDecoration(labelText: context.tr('bank_name')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _bankAccName,
            decoration: InputDecoration(labelText: context.tr('bank_account_name')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _bankAccNumber,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: context.tr('bank_account_number')),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: InfoRow(
                Icons.gavel,
                context.tr('penalty_info', {'amount': formatPrice(widget.salon.penaltyAmount)}),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.tr('save')),
          ),
        ]),
      ),
      const Divider(height: 40),
      Row(children: [
        Expanded(child: Text(context.tr('days_off'), style: theme.textTheme.titleMedium)),
        TextButton.icon(
          onPressed: _addDayOff,
          icon: const Icon(Icons.add),
          label: Text(context.tr('add_day_off')),
        ),
      ]),
      Text(context.tr('days_off_hint'), style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      if (_loadingDays)
        const Center(child: CircularProgressIndicator())
      else if (_daysOff.isEmpty)
        Text(context.tr('no_days_off'))
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _daysOff
              .map((d) => InputChip(
                    label: Text(fmtDate(context, d)),
                    onDeleted: () => _removeDayOff(d),
                  ))
              .toList(),
        ),
      const SizedBox(height: 24),
    ]);
  }
}
