import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

/// Separate registration form for salons: owner account (step 1) + salon details (step 2).
/// If the owner is already signed in but has no salon yet, only step 2 is shown.
class SalonRegisterScreen extends StatefulWidget {
  const SalonRegisterScreen({super.key});

  @override
  State<SalonRegisterScreen> createState() => _SalonRegisterScreenState();
}

class _SalonRegisterScreenState extends State<SalonRegisterScreen> {
  final _accountForm = GlobalKey<FormState>();
  final _salonForm = GlobalKey<FormState>();

  final _ownerName = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  final _salonName = TextEditingController();
  final _salonPhone = TextEditingController();
  final _address = TextEditingController();
  final _district = TextEditingController();
  final _description = TextEditingController();
  final _bankName = TextEditingController();
  final _bankAccName = TextEditingController();
  final _bankAccNumber = TextEditingController();

  TimeOfDay _open = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _close = const TimeOfDay(hour: 20, minute: 0);
  Uint8List? _photo;
  bool _photoError = false;
  bool _loading = false;

  late final int _total = Api.signedIn ? 1 : 2;
  late int _step = Api.signedIn ? 1 : 0;

  @override
  void dispose() {
    for (final c in [
      _ownerName, _ownerPhone, _email, _password, _salonName, _salonPhone,
      _address, _district, _description, _bankName, _bankAccName, _bankAccNumber,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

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

  Future<void> _submit() async {
    if (!_salonForm.currentState!.validate()) return;
    if (_photo == null) {
      setState(() => _photoError = true);
      return;
    }
    if (_minutes(_close) <= _minutes(_open)) {
      showSnack(context, context.tr('err_hours'));
      return;
    }
    setState(() => _loading = true);
    try {
      if (!Api.signedIn) {
        final res = await Api.signUp(
          email: _email.text.trim(),
          password: _password.text,
          fullName: _ownerName.text.trim(),
          phone: _ownerPhone.text.trim(),
          owner: true,
        );
        if (res.session == null) {
          // Email confirmation is on: the owner confirms, signs in, and finishes this form later.
          if (mounted) {
            showSnack(context, context.tr('confirm_email_salon'));
            Navigator.of(context).pop();
          }
          return;
        }
      }
      final url = await Api.uploadPhoto(_photo!, 'storefront');
      String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
      await Api.createSalon({
        'name': _salonName.text.trim(),
        'phone': _salonPhone.text.trim(),
        'address': _address.text.trim(),
        'district': opt(_district),
        'description': opt(_description),
        'storefront_photo_url': url,
        'open_time': timeToDb(_open),
        'close_time': timeToDb(_close),
        'bank_name': opt(_bankName),
        'bank_account_name': opt(_bankAccName),
        'bank_account_number': opt(_bankAccNumber),
      });
      Api.sessionChanged.value++;
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stepNumber = _total == 1 ? 1 : _step + 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('salon_register_title')),
        actions: [
          const LanguageButton(),
          if (Api.signedIn)
            IconButton(
              tooltip: context.tr('logout'),
              icon: const Icon(Icons.logout),
              onPressed: Api.signOut,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_total > 1) ...[
              LinearProgressIndicator(value: stepNumber / _total),
              const SizedBox(height: 8),
            ],
            Text(
              context.tr(_step == 0 ? 'step_account' : 'step_salon',
                  {'a': '$stepNumber', 'b': '$_total'}),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (_step == 0) _accountStep() else _salonStep(),
          ],
        ),
      ),
    );
  }

  Widget _accountStep() {
    return Form(
      key: _accountForm,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          controller: _ownerName,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.tr('owner_name')),
          validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _ownerPhone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: context.tr('owner_phone')),
          validator: (v) => (v == null || v.trim().length < 8) ? context.tr('invalid_phone') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: context.tr('email')),
          validator: (v) => (v == null || !v.contains('@')) ? context.tr('invalid_email') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(labelText: context.tr('password')),
          validator: (v) => (v == null || v.length < 6) ? context.tr('password_min') : null,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () {
            if (_accountForm.currentState!.validate()) setState(() => _step = 1);
          },
          child: Text(context.tr('next')),
        ),
      ]),
    );
  }

  Widget _salonStep() {
    final theme = Theme.of(context);
    return Form(
      key: _salonForm,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          controller: _salonName,
          decoration: InputDecoration(labelText: context.tr('salon_name')),
          validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _salonPhone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: context.tr('salon_phone')),
          validator: (v) => (v == null || v.trim().length < 8) ? context.tr('invalid_phone') : null,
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
        const SizedBox(height: 12),
        TextFormField(
          controller: _description,
          maxLines: 3,
          decoration: InputDecoration(labelText: context.tr('description')),
        ),
        const SizedBox(height: 20),
        PhotoPickerField(
          label: context.tr('storefront_photo'),
          hint: context.tr('storefront_photo_hint'),
          errorText: _photoError ? context.tr('photo_required') : null,
          onChanged: (b) => setState(() {
            _photo = b;
            _photoError = false;
          }),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(context.tr('bank_details')),
          subtitle: Text(context.tr('bank_details_hint')),
          childrenPadding: const EdgeInsets.only(bottom: 8),
          children: [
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
          ],
        ),
        const SizedBox(height: 8),
        Card(
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Icon(Icons.info_outline),
              const SizedBox(width: 10),
              Expanded(child: Text(context.tr('review_note'))),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          if (_total > 1 && _step == 1) ...[
            OutlinedButton(
              onPressed: _loading ? null : () => setState(() => _step = 0),
              child: Text(context.tr('back')),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(context.tr('submit_for_review')),
            ),
          ),
        ]),
      ]),
    );
  }
}
