import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../widgets.dart';
import 'salon_detail_screen.dart';

class SalonListScreen extends StatefulWidget {
  const SalonListScreen({super.key});

  @override
  State<SalonListScreen> createState() => _SalonListScreenState();
}

class _SalonListScreenState extends State<SalonListScreen> {
  late Future<List<Salon>> _future = Api.salons();
  String _query = '';

  Future<void> _refresh() async {
    final f = Api.salons();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: context.tr('search_hint'),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<Salon>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _refresh);
            final salons = snap.data!
                .where((s) => '${s.name} ${s.address} ${s.district ?? ''}'
                    .toLowerCase()
                    .contains(_query))
                .toList();
            if (salons.isEmpty) {
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(children: [
                  const SizedBox(height: 120),
                  Center(child: Text(context.tr('no_salons'), textAlign: TextAlign.center)),
                ]),
              );
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: salons.length,
                itemBuilder: (_, i) => _SalonCard(salon: salons[i]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _SalonCard extends StatelessWidget {
  final Salon salon;
  const _SalonCard({required this.salon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(top: 12),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => SalonDetailScreen(salon: salon))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SalonImage(url: salon.photoUrl, height: 150),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(salon.name, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(salon.area),
              const SizedBox(height: 2),
              Text('${context.tr('open')} ${salon.hoursLabel}', style: theme.textTheme.bodySmall),
            ]),
          ),
        ]),
      ),
    );
  }
}
