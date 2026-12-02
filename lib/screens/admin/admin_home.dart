import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

/// Admin: review salon registrations (approve / reject / suspend).
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  List<Salon>? _salons;
  Object? _loadError;
  bool _loading = true;

  static const _statuses = ['pending', 'approved', 'rejected', 'suspended'];

  @override
  void initState() {
    super.initState();
    _loadSalons();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    await _loadSalons();
  }

  Future<void> _loadSalons() async {
    try {
      final salons = await Api.allSalons();
      if (!mounted) return;
      setState(() {
        _salons = salons;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  Future<String?> _askReason({required bool required}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('reason')),
        content: TextField(
          controller: c,
          maxLines: 3,
          autofocus: true,
          decoration: InputDecoration(hintText: ctx.tr('reason_hint')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('cancel'))),
          FilledButton(
            onPressed: () {
              if (required && c.text.trim().isEmpty) return;
              Navigator.pop(ctx, c.text.trim());
            },
            child: Text(ctx.tr('confirm')),
          ),
        ],
      ),
    );
  }

  Future<void> _review(Salon s, String status) async {
    String? reason;
    if (status == 'rejected' || status == 'suspended') {
      reason = await _askReason(required: status == 'rejected');
      if (reason == null) return;
    }
    try {
      await Api.reviewSalon(s.id, status, reason: reason);
      if (!mounted) return;
      showSnack(context, context.tr('saved'));
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  void _showPhoto(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: InteractiveViewer(
          child: Image.network(url, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final salons = _salons ?? const <Salon>[];
    int count(String status) => salons.where((salon) => salon.status == status).length;

    return DefaultTabController(
      length: _statuses.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('admin_title')),
          actions: [
            IconButton(
                tooltip: context.tr('refresh'),
                icon: const Icon(Icons.refresh),
                onPressed: _loading ? null : _refresh),
            const LanguageButton(),
            IconButton(
                tooltip: context.tr('logout'),
                icon: const Icon(Icons.logout),
                onPressed: Api.signOut),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final status in _statuses)
                Tab(text: '${context.tr('salon_$status')} (${count(status)})'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? ErrorView(error: _loadError!, onRetry: _refresh)
                : TabBarView(
                    children: [
                      for (final status in _statuses)
                        _buildList(salons.where((salon) => salon.status == status).toList()),
                    ],
                  ),
      ),
    );
  }

  Widget _buildList(List<Salon> list) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: list.isEmpty
          ? ListView(children: [
              const SizedBox(height: 100),
              Center(child: Text(context.tr('admin_empty'))),
            ])
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) => _salonCard(list[i]),
            ),
    );
  }

  Widget _salonCard(Salon s) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => _showPhoto(s.photoUrl),
          child: Stack(children: [
            SalonImage(url: s.photoUrl, height: 170),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.zoom_in, color: Colors.white, size: 20),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(s.name, style: theme.textTheme.titleMedium)),
              salonChip(context, s.status),
            ]),
            const SizedBox(height: 8),
            InfoRow(Icons.place_outlined, s.area),
            InfoRow(Icons.phone_outlined, s.phone),
            InfoRow(Icons.schedule, s.hoursLabel),
            InfoRow(Icons.person_outline, '${s.ownerName ?? '-'} · ${s.ownerPhone ?? '-'}'),
            InfoRow(Icons.event, fmtDateTime(context, s.createdAt)),
            if ((s.rejectionReason ?? '').isNotEmpty)
              InfoRow(Icons.info_outline, '${context.tr('reason')}: ${s.rejectionReason}'),
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
              if (s.status == 'pending') ...[
                OutlinedButton(
                    onPressed: () => _review(s, 'rejected'), child: Text(context.tr('reject'))),
                FilledButton(
                    onPressed: () => _review(s, 'approved'), child: Text(context.tr('approve'))),
              ],
              if (s.status == 'approved')
                OutlinedButton(
                    onPressed: () => _review(s, 'suspended'), child: Text(context.tr('suspend'))),
              if (s.status == 'rejected' || s.status == 'suspended')
                FilledButton(
                    onPressed: () => _review(s, 'approved'), child: Text(context.tr('approve'))),
            ]),
          ]),
        ),
      ]),
    );
  }
}
