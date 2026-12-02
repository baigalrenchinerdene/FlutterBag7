import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';
import 'booking_screen.dart';

class SalonDetailScreen extends StatefulWidget {
  final Salon salon;
  const SalonDetailScreen({super.key, required this.salon});

  @override
  State<SalonDetailScreen> createState() => _SalonDetailScreenState();
}

class _SalonDetailScreenState extends State<SalonDetailScreen> {
  late Future<List<Service>> _services = Api.services(widget.salon.id);
  late Future<List<Stylist>> _stylists = Api.stylists(widget.salon.id);

  @override
  Widget build(BuildContext context) {
    final salon = widget.salon;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(salon.name)),
      body: ListView(children: [
        SalonImage(url: salon.photoUrl, height: 200),
        Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(salon.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            InfoRow(Icons.place_outlined, salon.area),
            InfoRow(Icons.phone_outlined, salon.phone),
            InfoRow(Icons.schedule, salon.hoursLabel),
            if ((salon.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(salon.description!),
            ],
            const SizedBox(height: 24),
            Text(context.tr('stylists'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            SizedBox(
              height: 130,
              child: FutureBuilder<List<Stylist>>(
                future: _stylists,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return ErrorView(
                        error: snap.error!,
                        onRetry: () =>
                            setState(() => _stylists = Api.stylists(salon.id)));
                  }
                  final list = snap.data!;
                  if (list.isEmpty) return Text(context.tr('no_stylists'));
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 16),
                    itemBuilder: (_, i) => _StylistTile(list[i]),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(context.tr('services'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            FutureBuilder<List<Service>>(
              future: _services,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return ErrorView(
                      error: snap.error!,
                      onRetry: () =>
                          setState(() => _services = Api.services(salon.id)));
                }
                final services = snap.data!;
                if (services.isEmpty) return Text(context.tr('no_services'));
                return Column(
                  children: services
                      .map((s) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(s.name),
                              subtitle: Text(
                                  '${s.durationMinutes} ${context.tr('min')} · ${formatPrice(s.price)}'),
                              trailing: FilledButton.tonal(
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => BookingScreen(
                                            salon: salon, service: s))),
                                child: Text(context.tr('book')),
                              ),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ]),
        ),
      ]),
    );
  }
}

class _StylistTile extends StatelessWidget {
  final Stylist stylist;
  const _StylistTile(this.stylist);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      child: Column(children: [
        StylistAvatar(url: stylist.photoUrl, name: stylist.name, radius: 36),
        const SizedBox(height: 6),
        Text(stylist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center),
        Text(experienceText(context, stylist.experienceYears),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
