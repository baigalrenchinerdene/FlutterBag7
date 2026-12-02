import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets.dart';
import 'admin/admin_home.dart';
import 'auth/salon_register_screen.dart';
import 'customer/customer_home.dart';
import 'owner/owner_home.dart';

class _Session {
  final Profile profile;
  final Salon? salon;
  _Session(this.profile, this.salon);
}

/// Opens the right half of the app for the signed-in user: customer, salon owner or admin.
class RoleRouter extends StatefulWidget {
  const RoleRouter({super.key});

  @override
  State<RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<RoleRouter> {
  late Future<_Session> _future = _load();

  @override
  void initState() {
    super.initState();
    Api.sessionChanged.addListener(_reload);
  }

  @override
  void dispose() {
    Api.sessionChanged.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  Future<_Session> _load() async {
    final p = await Api.myProfile();
    final s = p.role == 'owner' ? await Api.mySalon() : null;
    return _Session(p, s);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Session>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(actions: [
              IconButton(icon: const Icon(Icons.logout), onPressed: Api.signOut),
            ]),
            body: ErrorView(error: snap.error!, onRetry: _reload),
          );
        }
        final s = snap.data!;
        switch (s.profile.role) {
          case 'admin':
            return const AdminHome();
          case 'owner':
            // Owner who has not finished the salon form yet (e.g. closed the app mid-way)
            return s.salon == null
                ? const SalonRegisterScreen()
                : OwnerHome(initialSalon: s.salon!);
          default:
            return const CustomerHome();
        }
      },
    );
  }
}
