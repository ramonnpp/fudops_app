import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/order_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
import '../../../models/activity_log_model.dart';
import '../../../services/audit_service.dart';
import '../../../services/pos_service.dart';
import '../../../services/table_session_service.dart';
import '../../../services/table_service.dart';
import 'checkout_dialog.dart';

class TableSessionDetailDialog extends StatefulWidget {
  final TableModel table;
  final TableSessionModel session;
  final dynamic staff;
  const TableSessionDetailDialog({
    super.key,
    required this.table,
    required this.session,
    required this.staff,
  });

  @override
  State<TableSessionDetailDialog> createState() =>
      _TableSessionDetailDialogState();
}

class _TableSessionDetailDialogState extends State<TableSessionDetailDialog> {
  final _posService = PosService();
  final _sessionService = TableSessionService();
  final _tableService = TableService();
  final _auditService = AuditService();

  List<OrderModel> _bills = [];
  num _billTotal = 0;
  bool _loading = true;
  bool _closing = false;

  String get _qrPayload =>
      'https://fudops-guest-menu-2122.web.app/?token=${widget.session.sessionToken}';

  @override
  void initState() {
    super.initState();
    _loadBills();
  }

  Future<void> _loadBills() async {
    try {
      final bills = await _posService.getOpenBills(tableId: widget.table.id);
      if (!mounted) return;
      setState(() {
        _bills = bills;
        _billTotal = bills.fold<num>(0, (sum, o) => sum + o.grandTotal);
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _durationStr(DateTime start) {
    final d = DateTime.now().difference(start);
    if (d.inHours > 0) {
      return '${d.inHours}j ${d.inMinutes % 60}m';
    }
    return '${d.inMinutes}m';
  }

  Future<void> _closeSession() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppTheme.surface,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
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
                        Icons.warning_amber_rounded,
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
                            'Tutup Sesi Meja ${widget.table.tableNumber}',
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
                const SizedBox(height: 14),
                const Text(
                  'QR tamu akan dinonaktifkan. Pastikan semua tagihan sudah dibayar sebelum menutup sesi.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.danger,
                        ),
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Tutup Sesi'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirm != true) return;

    setState(() => _closing = true);
    try {
      // Catat dulu sebelum menutup — butuh snapshot tagihan yang belum lunas.
      final unpaidTotal = _billTotal;
      final staffId = _staffIdOf(widget.staff);
      await _sessionService.closeSession(widget.session.id);
      await _tableService.setAvailable(widget.table.id);

      await _auditService.log(
        actionType: AuditAction.forceCloseSession,
        staffId: staffId,
        description:
            'Tutup paksa sesi Meja ${widget.table.tableNumber} tanpa pelunasan.'
            '${unpaidTotal > 0 ? ' Tagihan belum lunas: ${CurrencyHelper.formatIDR(unpaidTotal)}.' : ''}',
        referenceTable: 'table_sessions',
        referenceId: widget.session.id,
        metadata: {
          'table_id': widget.table.id,
          'table_number': widget.table.tableNumber,
          'session_token': widget.session.sessionToken,
          'unpaid_total': unpaidTotal,
        },
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menutup sesi: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  /// staff bisa StaffModel atau dynamic; ambil id dengan aman.
  String? _staffIdOf(dynamic staff) {
    try {
      return staff?.id?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _showBill() async {
    if (_bills.isEmpty) return;
    final paid = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CheckoutDialog(
        table: widget.table,
        bills: _bills,
        staff: widget.staff,
      ),
    );
    if (paid == true) {
      // Sudah dibayar: tutup detail dialog, kembali ke denah meja kasir.
      if (mounted) Navigator.pop(context, true);
    } else {
      _loadBills();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: AppTheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // === Header ===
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sesi Meja Aktif',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Meja ${widget.table.tableNumber} • ${widget.table.capacity} Kursi',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // === Durasi ===
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    color: AppTheme.textSecondary,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Durasi: ${_durationStr(widget.session.openedAt)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // === QR Code ===
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.border, width: 2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      QrImageView(
                        data: _qrPayload,
                        version: QrVersions.auto,
                        size: 180,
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
                      const SizedBox(height: 10),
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
              const SizedBox(height: 10),
              Center(
                child: Text(
                  'Kode ${widget.session.sessionToken} • ${widget.table.capacity} Kursi',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // === Status tagihan ===
              if (_loading)
                const SizedBox(
                  height: 40,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _bills.isEmpty
                        ? AppTheme.accent.withValues(alpha: 0.1)
                        : AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _bills.isEmpty
                            ? Icons.info_outline_rounded
                            : Icons.receipt_long_rounded,
                        color: _bills.isEmpty
                            ? AppTheme.accent
                            : AppTheme.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _bills.isEmpty
                              ? 'Belum ada tagihan'
                              : 'Total Tagihan: ${CurrencyHelper.formatIDR(_billTotal)}',
                          style: TextStyle(
                            color: _bills.isEmpty
                                ? AppTheme.accent
                                : AppTheme.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // === Tombol aksi ===
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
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
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                      ),
                      onPressed: _bills.isEmpty ? null : _showBill,
                      icon: const Icon(Icons.receipt_long_rounded),
                      label: const Text('Lihat Tagihan'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _closing
                        ? AppTheme.textSecondary
                        : AppTheme.danger,
                  ),
                  onPressed: _closing ? null : _closeSession,
                  child: _closing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Tutup Sesi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
