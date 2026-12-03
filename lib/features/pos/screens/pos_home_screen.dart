import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/staff_model.dart';
import '../../../models/shift_model.dart';
import '../../../services/shift_service.dart';
import '../../../core/utils/currency_helper.dart';
import '../../auth/screens/staff_pin_screen.dart';
import '../widgets/open_shift_dialog.dart';

class PosHomeScreen extends StatefulWidget {
  final StaffModel staff;
  const PosHomeScreen({super.key, required this.staff});

  @override
  State<PosHomeScreen> createState() => _PosHomeScreenState();
}

class _PosHomeScreenState extends State<PosHomeScreen> {
  ShiftModel? _activeShift;
  bool _loading = true;
  final _shiftService = ShiftService();

  @override
  void initState() {
    super.initState();
    _loadShift();
  }

  Future<void> _loadShift() async {
    setState(() => _loading = true);
    try {
      final shifts = await _shiftService.getOpenShift();
      if (!mounted) return;
      setState(() {
        _activeShift = shifts.isNotEmpty ? shifts.first : null;
      });
      if (shifts.isEmpty) {
        await _showOpenShiftDialog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat data shift: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showOpenShiftDialog() async {
    if (!mounted) return;
    final result = await showDialog<ShiftModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OpenShiftDialog(staff: widget.staff),
    );
    if (result != null && mounted) {
      setState(() => _activeShift = result);
    } else if (mounted) {
      _goBack();
    }
  }

  void _goBack() {
    Navigator.of(
      context,
    ).pushReplacement(AppTheme.fadeSlideRoute(const StaffPinScreen()));
  }

  String get _shiftTimeStr {
    if (_activeShift == null) return '-';
    final t = _activeShift!.openedAt;
    return '${t.day}/${t.month}/${t.year} • ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.point_of_sale_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Text('Kasir FudOps'),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, size: 8, color: AppTheme.success),
                const SizedBox(width: 6),
                Text(
                  widget.staff.name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.success,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.lock_outline_rounded),
            onPressed: _goBack,
            tooltip: 'Kunci Layar / Ganti Kasir',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Banner Informasi Shift Aktif
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primaryDark],
                      ),
                    ),
                    child: isTablet
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildShiftInfoLeft(),
                              _buildShiftInfoRight(),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildShiftInfoLeft(),
                              const Divider(color: Colors.white24, height: 24),
                              _buildShiftInfoRight(),
                            ],
                          ),
                  ),
                  const SizedBox(height: 20),

                  // Kartu Area Kerja Utama (Placeholder Sprint 2)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 48,
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppTheme.accent.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.restaurant_menu_rounded,
                              size: 44,
                              color: AppTheme.accent,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Kasir Siap Melayani Pesanan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Denah meja, katalog menu, dan keranjang transaksi akan tampil di area ini pada Sprint 2.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildShiftInfoLeft() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.accent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'SHIFT KASIR AKTIF',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Halo, ${widget.staff.name}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Mulai bertugas: $_shiftTimeStr',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildShiftInfoRight() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Modal Awal Laci Kasir',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _activeShift != null
              ? CurrencyHelper.formatIDR(_activeShift!.openingCash)
              : 'Rp 0',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
