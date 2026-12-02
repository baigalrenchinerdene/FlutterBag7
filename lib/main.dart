import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'l10n/strings.dart';
import 'screens/auth/login_screen.dart';
import 'screens/role_router.dart';
import 'services/api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  await Lang.load();
  runApp(const SalonApp());
}

class SalonApp extends StatelessWidget {
  const SalonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Lang.code,
      builder: (context, code, _) => MaterialApp(
        title: 'Salon Booking',
        debugShowCheckedModeBanner: false,
        locale: Locale(code),
        supportedLocales: const [Locale('mn'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF8E3B72),
          inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        ),
        home: const AuthGate(),
      ),
    );
  }
}

/// Login screen when signed out, otherwise the home screen for the user's role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? db.auth.currentSession;
        return session == null ? const LoginScreen() : const RoleRouter();
      },
    );
  }
}
