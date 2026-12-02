import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../l10n/strings.dart';
import '../../utils.dart';

/// DEMO checkout: no real money moves. Used for both appointment fees and penalties.
/// Pops with `true` when the (fake) payment succeeded.
class PaymentScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final String reference;
  final num amount;
  final String? bankName, bankAccountName, bankAccountNumber;
  final Future<void> Function(String method) onPay;

  const PaymentScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.reference,
    required this.amount,
    required this.onPay,
    this.bankName,
    this.bankAccountName,
    this.bankAccountNumber,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = 'app_qr';
  bool _paying = false;
  final _cardForm = GlobalKey<FormState>();

  Future<void> _pay() async {
    if (_method == 'app_card' && !_cardForm.currentState!.validate()) return;
    setState(() => _paying = true);
    try {
      await Future.delayed(
          const Duration(milliseconds: 700)); // pretend to talk to a bank
      await widget.onPay(_method);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('checkout'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: Colors.amber.shade100,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Icon(Icons.science_outlined, color: Colors.black87),
              const SizedBox(width: 10),
              Expanded(
                child: Text(context.tr('demo_banner'),
                    style: const TextStyle(color: Colors.black87)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(widget.title, style: theme.textTheme.titleMedium),
              if (widget.subtitle.isNotEmpty) Text(widget.subtitle),
              const SizedBox(height: 8),
              Text(formatPrice(widget.amount),
                  style: theme.textTheme.headlineMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(context.tr('payment_method'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in const [
            ['app_qr', Icons.qr_code_2],
            ['app_card', Icons.credit_card],
            ['app_bank', Icons.account_balance_outlined],
          ])
            ChoiceChip(
              avatar: Icon(m[1] as IconData, size: 18),
              label: Text(context.tr('method_${m[0]}')),
              selected: _method == m[0],
              onSelected: (_) => setState(() => _method = m[0] as String),
            ),
        ]),
        const SizedBox(height: 16),
        if (_method == 'app_qr') _qr(),
        if (_method == 'app_card') _card(),
        if (_method == 'app_bank') _bank(),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _paying ? null : _pay,
          icon: _paying
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.lock_outline),
          label: Text(context.tr(_method == 'app_qr'
              ? 'simulate_scan'
              : _method == 'app_bank'
                  ? 'transfer_done'
                  : 'pay_now')),
        ),
        const SizedBox(height: 12),
        Text(context.tr('pay_at_salon_hint'),
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      ]),
    );
  }

  Widget _qr() => Column(children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: QrImageView(
            data: 'SALONBOOKING|${widget.reference}|${widget.amount.round()}',
            version: QrVersions.auto,
            size: 220,
          ),
        ),
        const SizedBox(height: 8),
        Text(context.tr('qr_hint'), textAlign: TextAlign.center),
      ]);

  Widget _card() => Form(
        key: _cardForm,
        child: Column(children: [
          Text(context.tr('card_demo_hint'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextFormField(
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: context.tr('card_number'),
                hintText: '4242 4242 4242 4242'),
            validator: (v) => (v == null || v.replaceAll(' ', '').length < 12)
                ? context.tr('required')
                : null,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                decoration: InputDecoration(
                    labelText: context.tr('card_expiry'), hintText: 'MM/YY'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? context.tr('required')
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'CVV'),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? context.tr('required')
                    : null,
              ),
            ),
          ]),
        ]),
      );

  Widget _bank() {
    final hasBank = (widget.bankAccountNumber ?? '').isNotEmpty;
    if (!hasBank) {
      return Text(context.tr('no_bank_details'), textAlign: TextAlign.center);
    }
    Widget row(String label, String value) => ListTile(
          dense: true,
          title: Text(label, style: Theme.of(context).textTheme.bodySmall),
          subtitle: Text(value, style: Theme.of(context).textTheme.titleSmall),
          trailing: IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              showSnack(context, context.tr('copied'));
            },
          ),
        );
    return Card(
      child: Column(children: [
        if ((widget.bankName ?? '').isNotEmpty)
          row(context.tr('bank_name'), widget.bankName!),
        if ((widget.bankAccountName ?? '').isNotEmpty)
          row(context.tr('bank_account_name'), widget.bankAccountName!),
        row(context.tr('bank_account_number'), widget.bankAccountNumber!),
        row(context.tr('transfer_reference'), widget.reference),
      ]),
    );
  }
}
