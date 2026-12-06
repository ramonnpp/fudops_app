import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/guest/screens/guest_entry_guard.dart';

// ignore_for_file: deprecated_member_use_from_packages
import 'utils/web_env_stub.dart'
    if (dart.library.html) 'utils/web_env_web.dart';

String? _getGuestToken() {
  try {
    final params = Uri.base.queryParameters;
    return params['token'] ?? params['session_token'];
  } catch (_) {
    return null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final guestToken = _getGuestToken();

  String? initError;
  try {
    if (kIsWeb) {
      // Web: fetch /env dari server via dart:html → parse manual
      final text = await fetchWebEnvText();
      if (text != null && text.isNotEmpty) {
        dotenv.loadFromString(envString: text);
      }
    } else {
      // Mobile: load dari .env file
      await dotenv.load(fileName: '.env');
    }

    final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
    final supabaseKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
      throw Exception(
        kIsWeb
            ? 'SUPABASE credentials kosong. Pastikan file env ada di Firebase Hosting.'
            : 'SUPABASE credentials kosong. Cek file .env di root project.',
      );
    }

    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  } catch (e) {
    initError = e.toString();
    debugPrint('SUPABASE INIT ERROR: $e');
  }

  runApp(MyApp(initError: initError, guestToken: guestToken));
}

class MyApp extends StatelessWidget {
  final String? initError;
  final String? guestToken;
  const MyApp({super.key, this.initError, this.guestToken});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FudOps',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: _resolveInitialScreen(),
    );
  }

  Widget _resolveInitialScreen() {
    if (initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Gagal terhubung ke sistem:\n$initError',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red, fontSize: 16),
            ),
          ),
        ),
      );
    }

    if (kIsWeb) return const GuestEntryGuard();
    if (guestToken != null) return const GuestEntryGuard();
    return const SplashScreen();
  }
}
