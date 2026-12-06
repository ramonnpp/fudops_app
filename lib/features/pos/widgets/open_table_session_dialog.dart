import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/staff_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
import '../../../services/table_session_service.dart';
import '../../../services/table_service.dart';

class OpenTableSessionDialog extends StatefulWidget {
  final TableModel table;
  final StaffModel staff;
  const OpenTableSessionDialog({
    super.key,
    required this.table,
    required this.staff,
  });

  @override
  State<OpenTableSessionDialog> createState() => _OpenTableSessionDialogState();
}

class _OpenTableSessionDialogState extends State<OpenTableSessionDialog> {
  final _sessionService = TableSessionService();
  final _tableService = TableService();
  int _guestCount = 2;
  bool _loading = false;
  bool _sessionCreated = false;
  String? _error;
  TableSessionModel? _session;

  // Alur dua langkah: 1) input jumlah tamu -> 2) tampil QR dinamis
  Future<void> _createSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await _sessionService.openSession(
        tableId: widget.table.id,
        staffId: widget.staff.id,
        guestCount: _guestCount,
      );
      // Update meja jadi occupied
      await _tableService.setOccupied(widget.table.id);
      if (!mounted) return;
      setState(() {
        _session = session;
        _sessionCreated = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: AppTheme.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _sessionCreated
              ? _buildQrView()
              : _buildGuestInputView(),
        ),
      ),
    );
  }

  Widget _buildGuestInputView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.table_restaurant_rounded,
                color: AppTheme.accent,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Buka Sesi Meja ${widget.table.tableNumber}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    widget.table.tableName ?? widget.table.area,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'Jumlah tamu yang duduk di meja ini (opsional):',
          style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildStepperButton(
              icon: Icons.remove_rounded,
              onTap: _guestCount > 1
                  ? () => setState(() => _guestCount--)
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '$_guestCount orang',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _buildStepperButton(
              icon: Icons.add_rounded,
              onTap: _guestCount < 20
                  ? () => setState(() => _guestCount++)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Sesi berlaku otomatis selama 120 menit. QR akan otomatis tidak berlaku setelah tagihan lunas atau sesi ditutup.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: const TextStyle(color: AppTheme.danger, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed:
                    _loading ? null : () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accent,
                ),
                onPressed: _loading ? null : _createSession,
                child: _loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Buka Sesi & Buat QR'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepperButton({required IconData icon, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: onTap != null
              ? AppTheme.primary.withValues(alpha: 0.1)
              : AppTheme.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: onTap != null ? AppTheme.primary : AppTheme.border,
        ),
      ),
    );
  }

  Widget _buildQrView() {
    final session = _session!;
    // Payload QR: URL deep link + session token (untuk halaman menu tamu)
    final qrPayload = 'https://fudops-guest-menu-2122.web.app/?token=${session.sessionToken}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.success,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sesi Meja Berhasil Dibuat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Cetak QR & serahkan ke tamu',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                QrImageView(
                  data: qrPayload,
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppTheme.primaryDark,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Meja ${widget.table.tableNumber}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'Kode ${session.sessionToken} • $_guestCount tamu',
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondary,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  // Cetak tiket QR (placeholder — terhubung ke printer termal di tahap lanjut)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Fitur cetak akan terhubung ke printer termal.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('Cetak Tiket QR'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                ),
                onPressed: () => Navigator.pop(context, session),
                child: const Text('Selesai'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
