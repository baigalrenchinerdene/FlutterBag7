import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';
import 'payment_screen.dart';

class _Data {
  final List<Appointment> appointments;
  final List<Penalty> penalties;
  _Data(this.appointments, this.penalties);
}

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  late Future<_Data> _future = _load();

  Future<_Data> _load() async {
    final r = await Future.wait([Api.myAppointments(), Api.myPenalties()]);
    return _Data(r[0] as List<Appointment>, r[1] as List<Penalty>);
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _payAppointment(Appointment a) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PaymentScreen(
        title: a.serviceName,
        subtitle: a.salonName ?? '',
        amount: a.price,
        reference: a.id.substring(0, 8).toUpperCase(),
        bankName: a.bankName,
        bankAccountName: a.bankAccountName,
        bankAccountNumber: a.bankAccountNumber,
        onPay: (m) => Api.payAppointment(a.id, m),
      ),
    ));
    if (ok == true && mounted) {
      showSnack(context, context.tr('payment_success'));
      _refresh();
    }
  }

  Future<void> _payPenalty(Penalty p) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PaymentScreen(
        title: context.tr('penalty_title'),
        subtitle: p.salonName ?? '',
        amount: p.amount,
        reference: p.id.substring(0, 8).toUpperCase(),
        bankName: p.bankName,
        bankAccountName: p.bankAccountName,
        bankAccountNumber: p.bankAccountNumber,
        onPay: (m) => Api.payPenalty(p.id, m),
      ),
    ));
    if (ok == true && mounted) {
      showSnack(context, context.tr('payment_success'));
      _refresh();
    }
  }

  Future<void> _cancel(Appointment a) async {
    final amount = formatPrice(a.salonPenalty ?? 10000);
    final ok = await confirmDialog(
      context,
      title: context.tr('cancel_title'),
      message: a.isFreeCancel
          ? context.tr('cancel_free_msg')
          : context.tr('cancel_penalty_msg', {'amount': amount}),
      confirmLabel: context.tr('cancel_confirm'),
    );
    if (!ok || !mounted) return;
    try {
      final penalty = await Api.cancel(a.id);
      if (!mounted) return;
      showSnack(
        context,
        penalty > 0
            ? context.tr('cancelled_penalty', {'amount': formatPrice(penalty)})
            : context.tr('cancelled_free'),
      );
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError)
          return ErrorView(error: snap.error!, onRetry: _refresh);

        final data = snap.data!;
        final owed = data.penalties.where((p) => p.isUnpaid).toList();
        final due = data.appointments.where((a) => a.isDue).toList();
        final upcoming = data.appointments
            .where((a) => a.isUpcoming)
            .toList()
            .reversed
            .toList();
        final history =
            data.appointments.where((a) => !a.isDue && !a.isUpcoming).toList();

        if (data.appointments.isEmpty && data.penalties.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(children: [
              const SizedBox(height: 120),
              Center(
                  child: Text(context.tr('no_appointments'),
                      textAlign: TextAlign.center)),
            ]),
          );
        }

        Widget header(String key) => Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(context.tr(key),
                  style: Theme.of(context).textTheme.titleMedium),
            );

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (owed.isNotEmpty || due.isNotEmpty)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    const Icon(Icons.info_outline),
                    const SizedBox(width: 10),
                    Expanded(child: Text(context.tr('balance_blocks_booking'))),
                  ]),
                ),
              ),
            if (owed.isNotEmpty) header('section_penalties'),
            ...owed.map((p) => _PenaltyCard(p, onPay: () => _payPenalty(p))),
            if (due.isNotEmpty) header('section_due'),
            ...due.map(
                (a) => _AppointmentCard(a, onPay: () => _payAppointment(a))),
            if (upcoming.isNotEmpty) header('section_upcoming'),
            ...upcoming.map((a) => _AppointmentCard(a, onCancel: () => _cancel(a))),
            if (history.isNotEmpty) header('section_history'),
            ...history.map((a) => _AppointmentCard(a)),
          ]),
        );
      },
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final Appointment a;
  final VoidCallback? onPay, onCancel;
  const _AppointmentCard(this.a, {this.onPay, this.onCancel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(a.serviceName, style: theme.textTheme.titleMedium)),
            appointmentChip(context, a),
          ]),
          const SizedBox(height: 4),
          Text(a.salonName ?? ''),
          Text(a.salonAddress ?? '', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          InfoRow(Icons.event, fmtDateTime(context, a.startsAt)),
          InfoRow(Icons.person_outline,
              '${a.stylistName} · ${formatPrice(a.price)}'),
          if (a.status == 'completed' && a.paymentMethod != null)
            InfoRow(
                Icons.check_circle_outline,
                context.tr('paid_by',
                    {'method': methodLabel(context, a.paymentMethod)})),
          if (a.status == 'cancelled' && a.cancelledBy == 'salon')
            InfoRow(Icons.info_outline, context.tr('cancelled_by_salon')),
          if ((a.notes ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('${context.tr('note')}: ${a.notes}',
                  style: theme.textTheme.bodySmall),
            ),
          if (onPay != null)
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onPay,
                icon: const Icon(Icons.payments_outlined),
                label: Text(
                    context.tr('pay_amount', {'amount': formatPrice(a.price)})),
              ),
            ),
          if (onCancel != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: onCancel, child: Text(context.tr('cancel'))),
            ),
        ]),
      ),
    );
  }
}

class _PenaltyCard extends StatelessWidget {
  final Penalty p;
  final VoidCallback onPay;
  const _PenaltyCard(this.p, {required this.onPay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(context.tr('penalty_${p.reason}'),
                    style: theme.textTheme.titleMedium)),
            Text(formatPrice(p.amount),
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: theme.colorScheme.error)),
          ]),
          const SizedBox(height: 4),
          Text(p.salonName ?? ''),
          if (p.appointmentStart != null)
            Text(
                '${p.serviceName ?? ''} · ${fmtDateTime(context, p.appointmentStart!)}',
                style: theme.textTheme.bodySmall),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: onPay,
              icon: const Icon(Icons.payments_outlined),
              label: Text(
                  context.tr('pay_amount', {'amount': formatPrice(p.amount)})),
            ),
          ),
        ]),
      ),
    );
  }
}
