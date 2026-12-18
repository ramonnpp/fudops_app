import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/staff_model.dart';
import 'outlet_settings_screen.dart';
import 'menu_manager_screen.dart';
import 'table_manager_screen.dart';
import 'staff_manager_screen.dart';
import 'audit_log_screen.dart';
import 'backoffice_dashboard_screen.dart';

/// Pintu masuk modul backoffice admin/manajer.
/// Menampung menu ke modul manajemen (Outlet, Menu, dst. bertahap).
class AdminHomeScreen extends StatelessWidget {
  final StaffModel staff;
  const AdminHomeScreen({super.key, required this.staff});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Manajemen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(),
          const SizedBox(height: 16),
          _tile(
            context,
            icon: Icons.storefront_rounded,
            title: 'Pengaturan Outlet',
            subtitle: 'Profil, pajak, service charge, QRIS, durasi sesi QR',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(OutletSettingsScreen(staff: staff)),
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            context,
            icon: Icons.restaurant_menu_rounded,
            title: 'Manajemen Menu',
            subtitle: 'Tambah & atur kategori, menu, harga, dan foto',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(MenuManagerScreen(staff: staff)),
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            context,
            icon: Icons.table_restaurant_rounded,
            title: 'Manajemen Meja',
            subtitle: 'Tambah & atur meja, zona, dan kapasitas',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(TableManagerScreen(staff: staff)),
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            context,
            icon: Icons.badge_rounded,
            title: 'Manajemen Staf',
            subtitle: 'Akun staf, jabatan, dan PIN',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(StaffManagerScreen(staff: staff)),
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            context,
            icon: Icons.history_rounded,
            title: 'Audit Log',
            subtitle: 'Jejak aktivitas sensitif: tutup paksa, ubah harga, void',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(AuditLogScreen(staff: staff)),
            ),
          ),
          const SizedBox(height: 10),
          _tile(
            context,
            icon: Icons.insights_rounded,
            title: 'Dashboard & Laporan',
            subtitle: 'Omzet, menu terlaris, rekap shift',
            onTap: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(BackofficeDashboardScreen(staff: staff)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, AppTheme.primaryDark],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.admin_panel_settings_rounded,
              color: Colors.white, size: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Backoffice FudOps',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Masuk sebagai ${staff.name}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool comingSoon = false,
  }) {
    final enabled = onTap != null && !comingSoon;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onTap : null,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppTheme.primary, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (comingSoon)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Segera',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.accent,
                      ),
                    ),
                  )
                else
                  const Icon(Icons.chevron_right_rounded,
                      color: AppTheme.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
