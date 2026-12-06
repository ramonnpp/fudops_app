import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/guest_service.dart';
import 'guest_menu_screen.dart';
import 'session_expired_screen.dart';

/// Entry point Guest Web — validasi token dari URL
class GuestEntryGuard extends StatefulWidget {
  const GuestEntryGuard({super.key});

  @override
  State<GuestEntryGuard> createState() => _GuestEntryGuardState();
}

class _GuestEntryGuardState extends State<GuestEntryGuard> {
  final _guestService = GuestService();
  bool _loading = true;
  String? _error;
  bool _noToken = false; // ← TRUE kalau URL tanpa token
  Map<String, dynamic>? _sessionData;

  @override
  void initState() {
    super.initState();
    _validateToken();
  }

  Future<void> _validateToken() async {
    // Ambil token dari URL query parameter
    final token = _getTokenFromUrl();
    if (token == null || token.isEmpty) {
      setState(() {
        _loading = false;
        _noToken = true;
      });
      return;
    }

    try {
      final data = await _guestService.getSessionMenu(token);
      if (!mounted) return;

      if (data['valid'] == true) {
        setState(() {
          _sessionData = data;
          _loading = false;
        });
      } else {
        setState(() {
          _loading = false;
          _error = data['error'] ?? 'Sesi tidak ditemukan atau sudah berakhir.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Gagal memuat menu. Coba lagi nanti.\n${e.toString()}';
        });
      }
    }
  }

  String? _getTokenFromUrl() {
    // Flutter web: Uri.base ada dan bisa baca queryParameters
    // Flutter mobile: Uri.base.queryParameters akan kosong
    try {
      final params = Uri.base.queryParameters;
      return params['token'] ?? params['session_token'];
    } catch (e) {
      // fallback: coba dari platform channel atau argument
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.qr_code_rounded,
                  size: 48,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Memuat Menu...',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(
                height: 24, width: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return SessionExpiredScreen(message: _error);
    }

    if (_noToken) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 64,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Pindai QR untuk Memesan',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Akses halaman ini dengan memindai\nQR code di meja Anda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_sessionData != null) {
      // Ambil token dari URL (karena sessionData tidak berisi token)
      final token = _getTokenFromUrl() ?? '';
      return GuestMenuScreen(
        sessionToken: token,
        sessionData: _sessionData!,
      );
    }

    return const SessionExpiredScreen(
      message: 'Terjadi kesalahan. Silakan pindai ulang QR.',
    );
  }
}
