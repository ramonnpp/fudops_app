import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/outlet_login_screen.dart';
import 'features/auth/screens/staff_pin_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;

  try {
    await dotenv.load(fileName: '.env');
    final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
    final supabaseKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
      throw Exception(
        'SUPABASE_URL atau SUPABASE_ANON_KEY kosong di file .env',
      );
    }

    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  } catch (e, stack) {
    initError = e.toString();
    debugPrint('SUPABASE INIT ERROR: $e');
    debugPrint('$stack');
  }

  runApp(MyApp(initError: initError));
}

class MyApp extends StatelessWidget {
  final String? initError;
  const MyApp({super.key, this.initError});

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
    // Jika gagal inisialisasi, tampilkan pesan error di layar agar tidak hitam kosong
    if (initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              'Gagal terhubung ke sistem:\n$initError',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red, fontSize: 16),
            ),
          ),
        ),
      );
    }

    final session = Supabase.instance.client.auth.currentSession;
    return session != null ? const StaffPinScreen() : const OutletLoginScreen();
  }
}
