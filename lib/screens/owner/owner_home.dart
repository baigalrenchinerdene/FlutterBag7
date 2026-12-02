import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';
import 'owner_bookings_screen.dart';
import 'owner_salon_screen.dart';
import 'owner_services_screen.dart';
import 'owner_stylists_screen.dart';

class OwnerHome extends StatefulWidget {
  final Salon initialSalon;
  const OwnerHome({super.key, required this.initialSalon});

  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  late Salon _salon = widget.initialSalon;
  int _tab = 0;

  Future<void> _reloadSalon() async {
    try {
      final s = await Api.mySalon();
      if (s != null && mounted) setState(() => _salon = s);
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  Future<void> _resubmit() async {
    try {
      await Api.resubmitSalon();
      await _reloadSalon();
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    }
  }

  Widget _banner() {
    final theme = Theme.of(context);
    switch (_salon.status) {
      case 'approved':
        return const SizedBox.shrink();
      case 'rejected':
        return Card(
          margin: const EdgeInsets.all(12),
          color: theme.colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('banner_rejected'),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if ((_salon.rejectionReason ?? '').isNotEmpty)
                Text('${context.tr('reason')}: ${_salon.rejectionReason}'),
              const SizedBox(height: 8),
              FilledButton(onPressed: _resubmit, child: Text(context.tr('resubmit'))),
            ]),
          ),
        );
      case 'suspended':
        return Card(
          margin: const EdgeInsets.all(12),
          color: theme.colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
                '${context.tr('banner_suspended')}'
                '${(_salon.rejectionReason ?? '').isNotEmpty ? '\n${context.tr('reason')}: ${_salon.rejectionReason}' : ''}'),
          ),
        );
      default:
        return Card(
          margin: const EdgeInsets.all(12),
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Icon(Icons.hourglass_top),
              const SizedBox(width: 10),
              Expanded(child: Text(context.tr('banner_pending'))),
            ]),
          ),
        );
    }
  }

  Widget _page() {
    switch (_tab) {
      case 0:
        return const OwnerBookingsScreen();
      case 1:
        return OwnerServicesScreen(salon: _salon);
      case 2:
        return OwnerStylistsScreen(salon: _salon);
      default:
        return OwnerSalonScreen(salon: _salon, onSaved: _reloadSalon);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Flexible(child: Text(_salon.name, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          salonChip(context, _salon.status),
        ]),
        actions: [
          IconButton(
            tooltip: context.tr('refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: _reloadSalon,
          ),
          const LanguageButton(),
          IconButton(
            tooltip: context.tr('logout'),
            icon: const Icon(Icons.logout),
            onPressed: Api.signOut,
          ),
        ],
      ),
      body: Column(children: [
        _banner(),
        Expanded(child: _page()),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.event_note_outlined), label: context.tr('tab_bookings')),
          NavigationDestination(
              icon: const Icon(Icons.content_cut), label: context.tr('tab_services')),
          NavigationDestination(
              icon: const Icon(Icons.people_outline), label: context.tr('tab_stylists')),
          NavigationDestination(
              icon: const Icon(Icons.storefront_outlined), label: context.tr('tab_salon')),
        ],
      ),
    );
  }
}
