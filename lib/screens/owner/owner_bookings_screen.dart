import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

class _Data {
  final List<Appointment> appts;
  final List<Penalty> penalties;
  _Data(this.appts, this.penalties);
}

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({super.key});

  @override
  State<OwnerBookingsScreen> createState() => _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  late Future<_Data> _future = _load();

  Future<_Data> _load() async {
    final r =
        await Future.wait([Api.ownerAppointments(), Api.ownerPenalties()]);
    return _Data(r[0] as List<Appointment>, r[1] as List<Penalty>);
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _run(Future<void> Function() action,
      [String? successKey]) async {
    try {
      await action();
      if (!mounted) return;
      if (successKey != null) showSnack(context, context.tr(successKey));
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  Future<void> _confirmPayment(Appointment a) async {
    final m = await pickOwnerMethod(context);
    if (m == null) return;
    await _run(() => Api.confirmPayment(a.id, m), 'payment_confirmed');
  }

  Future<void> _noShow(Appointment a) async {
    final ok = await confirmDialog(context,
        title: context.tr('no_show'),
        message: context.tr('no_show_msg'),
        confirmLabel: context.tr('no_show'));
    if (ok) await _run(() => Api.markNoShow(a.id), 'marked_no_show');
  }

  Future<void> _cancel(Appointment a) async {
    final ok = await confirmDialog(context,
        title: context.tr('cancel_title'),
        message: context.tr('owner_cancel_msg'));
    if (ok) await _run(() => Api.ownerCancel(a.id), 'cancelled_free_owner');
  }

  Future<void> _penaltyPaid(Penalty p) async {
    final m = await pickOwnerMethod(context);
    if (m == null) return;
    await _run(() => Api.markPenaltyPaid(p.id, m), 'payment_confirmed');
  }

  Map<String, num> _todayIncome(_Data d) {
    final now = DateTime.now();
    bool today(DateTime? t) =>
        t != null &&
        t.year == now.year &&
        t.month == now.month &&
        t.day == now.day;
    final m = <String, num>{};
    for (final a in d.appts) {
      if (a.status == 'completed' &&
          today(a.paidAt) &&
          a.paymentMethod != null) {
        m[a.paymentMethod!] = (m[a.paymentMethod!] ?? 0) + a.price;
      }
    }
    for (final p in d.penalties) {
      if (p.status == 'paid' && today(p.paidAt) && p.paymentMethod != null) {
        m[p.paymentMethod!] = (m[p.paymentMethod!] ?? 0) + p.amount;
      }
    }
    return m;
  }

  Widget _list(List<Widget> children, String emptyKey) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: children.isEmpty
          ? ListView(children: [
              const SizedBox(height: 100),
              Center(
                  child:
                      Text(context.tr(emptyKey), textAlign: TextAlign.center)),
            ])
          : ListView(padding: const EdgeInsets.all(12), children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(error: snap.error!, onRetry: _refresh);
        }
        final d = snap.data!;
        final due = d.appts.where((a) => a.isDue).toList();
        final upcoming =
            d.appts.where((a) => a.isUpcoming).toList().reversed.toList();
        final history =
            d.appts.where((a) => !a.isDue && !a.isUpcoming).toList();
        final pens = [...d.penalties]..sort((a, b) {
            if (a.isUnpaid != b.isUnpaid) return a.isUnpaid ? -1 : 1;
            return b.createdAt.compareTo(a.createdAt);
          });
        final unpaidCount = d.penalties.where((p) => p.isUnpaid).length;
        final income = _todayIncome(d);
        final total = income.values.fold<num>(0, (s, v) => s + v);

        return DefaultTabController(
          length: 4,
          child: Column(children: [
            TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(text: '${context.tr('tab_due')} (${due.length})'),
              Tab(text: '${context.tr('tab_upcoming')} (${upcoming.length})'),
              Tab(text: context.tr('tab_history')),
              Tab(text: '${context.tr('tab_penalties')} ($unpaidCount)'),
            ]),
            Expanded(
              child: TabBarView(children: [
                _list(
                  due
                      .map((a) => _ApptCard(a, actions: [
                            OutlinedButton(
                                onPressed: () => _noShow(a),
                                child: Text(context.tr('no_show'))),
                            FilledButton.icon(
                              onPressed: () => _confirmPayment(a),
                              icon: const Icon(Icons.check),
                              label: Text(context.tr('confirm_payment')),
                            ),
                          ]))
                      .toList(),
                  'empty_due',
                ),
                _list(
                  upcoming
                      .map((a) => _ApptCard(a, actions: [
                            TextButton(
                                onPressed: () => _cancel(a),
                                child: Text(context.tr('cancel'))),
                          ]))
                      .toList(),
                  'empty_upcoming',
                ),
                _list([
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.tr('income_today'),
                                style: Theme.of(context).textTheme.titleSmall),
                            Text(formatPrice(total),
                                style:
                                    Theme.of(context).textTheme.headlineSmall),
                            if (income.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(income.entries
                                    .map((e) =>
                                        '${methodLabel(context, e.key)}: ${formatPrice(e.value)}')
                                    .join('  ·  ')),
                              ),
                          ]),
                    ),
                  ),
                  ...history.map((a) => _ApptCard(a)),
                ], 'empty_history'),
                _list(
                  pens
                      .map((p) => _PenaltyCard(p,
                          onPaid: p.isUnpaid ? () => _penaltyPaid(p) : null))
                      .toList(),
                  'empty_penalties',
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _ApptCard extends StatelessWidget {
  final Appointment a;
  final List<Widget> actions;
  const _ApptCard(this.a, {this.actions = const []});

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
                child: Text(a.customerName ?? '-',
                    style: theme.textTheme.titleMedium)),
            appointmentChip(context, a),
          ]),
          if ((a.customerPhone ?? '').isNotEmpty)
            Text(a.customerPhone!, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          InfoRow(
              Icons.content_cut, '${a.serviceName} · ${formatPrice(a.price)}'),
          InfoRow(Icons.person_outline, a.stylistName),
          InfoRow(Icons.event, fmtDateTime(context, a.startsAt)),
          if (a.status == 'completed' && a.paymentMethod != null)
            InfoRow(
                Icons.check_circle_outline,
                context.tr('paid_by',
                    {'method': methodLabel(context, a.paymentMethod)})),
          if ((a.notes ?? '').isNotEmpty)
            Text('${context.tr('note')}: ${a.notes}',
                style: theme.textTheme.bodySmall),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
            ),
        ]),
      ),
    );
  }
}

class _PenaltyCard extends StatelessWidget {
  final Penalty p;
  final VoidCallback? onPaid;
  const _PenaltyCard(this.p, {this.onPaid});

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
                child: Text(p.customerName ?? '-',
                    style: theme.textTheme.titleMedium)),
            StatusChip(
              context.tr(p.isUnpaid ? 'penalty_unpaid' : 'penalty_paid'),
              p.isUnpaid ? Colors.red.shade700 : Colors.green.shade700,
            ),
          ]),
          if ((p.customerPhone ?? '').isNotEmpty)
            Text(p.customerPhone!, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          InfoRow(Icons.gavel,
              '${context.tr('penalty_${p.reason}')} · ${formatPrice(p.amount)}'),
          if (p.appointmentStart != null)
            InfoRow(Icons.event,
                '${p.serviceName ?? ''} · ${fmtDateTime(context, p.appointmentStart!)}'),
          if (!p.isUnpaid && p.paymentMethod != null)
            InfoRow(
                Icons.check_circle_outline,
                context.tr('paid_by',
                    {'method': methodLabel(context, p.paymentMethod)})),
          if (onPaid != null)
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onPaid,
                icon: const Icon(Icons.check),
                label: Text(context.tr('mark_paid')),
              ),
            ),
        ]),
      ),
    );
  }
}
