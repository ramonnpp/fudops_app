import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/staff_model.dart';
import '../../auth/screens/staff_pin_screen.dart';

class KitchenHomeScreen extends StatefulWidget {
  final StaffModel staff;
  const KitchenHomeScreen({super.key, required this.staff});

  @override
  State<KitchenHomeScreen> createState() => _KitchenHomeScreenState();
}

class _KitchenHomeScreenState extends State<KitchenHomeScreen> {
  static const Color kdsBg = Color(0xFF0F172A);
  static const Color kdsSurface = Color(0xFF1E293B);
  static const Color kdsBorder = Color(0xFF334155);

  void _goBack() {
    Navigator.of(
      context,
    ).pushReplacement(AppTheme.fadeSlideRoute(const StaffPinScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kdsBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: kdsSurface,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.soup_kitchen_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Layar Dapur (KDS)',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, size: 8, color: AppTheme.accent),
                const SizedBox(width: 6),
                Text(
                  widget.staff.name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.lock_outline_rounded, color: Colors.white70),
            onPressed: _goBack,
            tooltip: 'Kunci Layar / Ganti Staf',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: kdsSurface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: kdsBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      size: 52,
                      color: AppTheme.accent,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Menunggu Pesanan Masuk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pesanan baru dari kasir akan muncul secara otomatis di layar ini secara real-time (Sprint 4).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Colors.white60,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
