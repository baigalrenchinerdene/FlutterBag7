import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../services/api.dart';
import '../../widgets.dart';
import 'my_appointments_screen.dart';
import 'salon_list_screen.dart';

class CustomerHome extends StatefulWidget {
  const CustomerHome({super.key});

  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<CustomerHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(_tab == 0 ? 'find_salon' : 'my_appointments')),
        actions: [
          const LanguageButton(),
          IconButton(
            tooltip: context.tr('logout'),
            icon: const Icon(Icons.logout),
            onPressed: Api.signOut,
          ),
        ],
      ),
      // Pages are rebuilt when switching tabs, so data is always fresh.
      body: _tab == 0 ? const SalonListScreen() : const MyAppointmentsScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.storefront_outlined), label: context.tr('tab_salons')),
          NavigationDestination(
              icon: const Icon(Icons.event_note_outlined), label: context.tr('tab_appointments')),
        ],
      ),
    );
  }
}
