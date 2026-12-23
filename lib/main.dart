import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/offline_database.dart';
import 'pages/home.dart';
import 'pages/login.dart';
import 'providers/auth_provider.dart';
<<<<<<< HEAD
=======
import 'providers/sync_provider.dart';
import 'services/sync/sync_service.dart';
>>>>>>> origin/ai_assistant_page
import 'theme/app_theme.dart';

// Pass at build time: --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
// The anon key is public by design (RLS protects data). Never embed a
// service_role or Gemini key in the app (NFR-02).
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Light icons on the dark EyeFlow header; transparent bars so the header
  // colour runs edge to edge.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppPalette.canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

<<<<<<< HEAD
=======
  // Initialize persistent local storage before repositories/providers start.
  if (!kIsWeb) {
    await OfflineDatabase.instance.initialize();
  }

>>>>>>> origin/ai_assistant_page
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseAnonKey,
  );
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider()..restoreSession(),
        ),
        if (!kIsWeb)
          ChangeNotifierProvider(
            create: (_) => SyncProvider(SyncService()),
          ),
      ],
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
      // Single source of truth for the look of every page (theme/app_theme.dart).
      theme: AppTheme.light(),
      // Keep text legible if the device is set to a very large font scale.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      // FR-01: logged out -> LoginPage, logged in -> role-filtered dashboard.
      // The swap is cross-faded so sign-in doesn't feel like a hard cut.
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) => AnimatedSwitcher(
          duration: AppMotion.slow,
          switchInCurve: AppMotion.curve,
          child: auth.isLoggedIn
              ? const HomeDashboardPage(key: ValueKey('dashboard'))
              : const LoginPage(key: ValueKey('login')),
        ),
      ),
    );
  }
}
