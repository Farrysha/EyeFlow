import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pages/home.dart';
import 'pages/login.dart';
import 'providers/auth_provider.dart';

// Pass at build time: --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
// The anon key is public by design (RLS protects data). Never embed a
// service_role or Gemini key in the app (NFR-02).
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseAnonKey,
  );
  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider()..restoreSession(),
      child: const EyeFlowApp(),
    ),
  );
}

class EyeFlowApp extends StatelessWidget {
  const EyeFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EYE FLOW',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF1A1A),
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
      ),
      // FR-01: logged out -> LoginPage, logged in -> role-filtered dashboard.
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) =>
            auth.isLoggedIn ? const HomeDashboardPage() : const LoginPage(),
      ),
    );
  }
}
