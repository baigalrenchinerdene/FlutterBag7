import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

class BookingScreen extends StatefulWidget {
  final Salon salon;
  final Service service;
  const BookingScreen({super.key, required this.salon, required this.service});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _notes = TextEditingController();
  late final List<DateTime> _days;
  DateTime? _day;
  Set<DateTime> _daysOff = {};

  List<Stylist> _stylists = [];
  Stylist? _stylist;
  List<DateTime> _slots = [];
  DateTime? _slot;

  bool _loading = true;
  bool _loadingSlots = false;
  bool _booking = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _days =
        List.generate(14, (i) => DateTime(now.year, now.month, now.day + i));
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        Api.stylists(widget.salon.id),
        Api.daysOff(widget.salon.id),
      ]);
      if (!mounted) return;
      final stylists = results[0] as List<Stylist>;
      final off = (results[1] as List<DateTime>)
          .map((d) => DateTime(d.year, d.month, d.day))
          .toSet();
      setState(() {
        _stylists = stylists;
        _stylist = stylists.isNotEmpty ? stylists.first : null;
        _daysOff = off;
        _day = _days
            .cast<DateTime?>()
            .firstWhere((d) => !off.contains(d), orElse: () => null);
        _loading = false;
      });
      _loadSlots();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadSlots() async {
    final stylist = _stylist;
    final day = _day;
    if (stylist == null || day == null) {
      setState(() => _slots = []);
      return;
    }
    setState(() {
      _loadingSlots = true;
      _slot = null;
    });
    try {
      final open = widget.salon.open, close = widget.salon.close;
      final start =
          DateTime(day.year, day.month, day.day, open.hour, open.minute);
      final end =
          DateTime(day.year, day.month, day.day, close.hour, close.minute);
      final busy = await Api.busySlots(stylist.id, start, end);
      if (!mounted || stylist != _stylist || day != _day)
        return; // user changed selection
      setState(() {
        _slots = buildSlots(
          dayStart: start,
          dayEnd: end,
          durationMin: widget.service.durationMinutes,
          busy: busy,
        );
        _loadingSlots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _slots = [];
        _loadingSlots = false;
      });
      showSnack(context, errorText(context, e));
    }
  }

  Future<void> _confirm() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final okText = context.tr('booked_ok');
    setState(() => _booking = true);
    try {
      await Api.book(
        serviceId: widget.service.id,
        stylistId: _stylist!.id,
        startsAt: _slot!,
        notes: _notes.text,
      );
      nav.popUntil((r) => r.isFirst);
      messenger.showSnackBar(SnackBar(content: Text(okText)));
    } catch (e) {
      if (!mounted) return;
      showSnack(context, errorText(context, e));
      _loadSlots(); // the slot may have just been taken
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = widget.service;
    final locale = Localizations.localeOf(context).languageCode;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_loadError != null) {
      body = ErrorView(error: _loadError!, onRetry: _load);
    } else if (_stylists.isEmpty) {
      body = Center(child: Text(context.tr('no_stylists')));
    } else {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.content_cut),
            title: Text(service.name),
            subtitle: Text(
                '${widget.salon.name} · ${service.durationMinutes} ${context.tr('min')}'),
            trailing: Text(formatPrice(service.price),
                style: theme.textTheme.titleMedium),
          ),
        ),
        const SizedBox(height: 16),
        Text(context.tr('choose_stylist'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _stylists.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final s = _stylists[i];
              final selected = _stylist?.id == s.id;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() => _stylist = s);
                  _loadSlots();
                },
                child: Container(
                  width: 100,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: selected ? theme.colorScheme.primaryContainer : null,
                    border: Border.all(
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.dividerColor,
                        width: selected ? 2 : 1),
                  ),
                  child: Column(children: [
                    StylistAvatar(url: s.photoUrl, name: s.name, radius: 30),
                    const SizedBox(height: 6),
                    Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(experienceText(context, s.experienceYears),
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text(context.tr('choose_date'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _days.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final d = _days[i];
              final off = _daysOff.contains(d);
              return ChoiceChip(
                selected: d == _day,
                label: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(DateFormat.E(locale).format(d)),
                      Text('${d.day}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                    ]),
                onSelected: off
                    ? null
                    : (_) {
                        setState(() => _day = d);
                        _loadSlots();
                      },
              );
            },
          ),
        ),
        if (_daysOff.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(context.tr('days_off_note'),
                style: theme.textTheme.bodySmall),
          ),
        const SizedBox(height: 16),
        Text(context.tr('choose_time'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_loadingSlots)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()))
        else if (_slots.isEmpty)
          Text(context.tr('no_slots'))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _slots
                .map((t) => ChoiceChip(
                      label: Text(fmtTime(t)),
                      selected: _slot == t,
                      onSelected: (_) => setState(() => _slot = t),
                    ))
                .toList(),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _notes,
          maxLines: 2,
          decoration: InputDecoration(labelText: context.tr('notes_optional')),
        ),
        const SizedBox(height: 16),
        Card(
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InfoRow(
                Icons.payments_outlined,
                context.tr('pay_after_note'),
              ),
              InfoRow(
                Icons.event_busy_outlined,
                context.tr('cancel_policy_note',
                    {'amount': formatPrice(widget.salon.penaltyAmount)}),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: (_slot == null || _booking) ? null : _confirm,
          child: _booking
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_slot == null
                  ? context.tr('pick_time')
                  : context.tr('confirm_booking',
                      {'when': fmtDateTime(context, _slot!)})),
        ),
      ]);
    }

    return Scaffold(
        appBar: AppBar(title: Text(context.tr('book_appointment'))),
        body: body);
  }
}
