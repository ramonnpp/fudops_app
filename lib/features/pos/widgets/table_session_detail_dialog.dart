import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/order_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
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
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: AppTheme.accent, size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tutup Sesi Meja?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'QR tamu akan dinonaktifkan. '
              'Pastikan semua tagihan sudah dibayar.',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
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
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Tutup Sesi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    setState(() => _closing = true);
    try {
      await _sessionService.closeSession(widget.session.id);

      // Update status meja → available
      await _tableService.setAvailable(widget.table.id);

      if (!mounted) return;
      Navigator.pop(context, true); // → reload table map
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

  Future<void> _showBill() async {
    if (_bills.isEmpty) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => CheckoutDialog(
        table: widget.table,
        bills: _bills,
        staff: widget.staff,
      ),
    );
    _loadBills(); // refresh setelah checkout
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:
                        const Icon(Icons.table_bar, color: AppTheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Meja ${widget.table.tableNumber}',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${widget.session.guestCount} tamu • ${_durationStr(widget.session.openedAt)}',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textSecondary),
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
              const SizedBox(height: 20),

              // QR Code
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  children: [
                    QrImageView(
                      data: _qrPayload,
                      version: QrVersions.auto,
                      size: 160,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _qrPayload,
                      style: const TextStyle(
                          fontSize: 9, color: AppTheme.textSecondary),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Status tagihan
              if (_loading)
                const SizedBox(
                  height: 40,
                  child: Center(
                      child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )),
                )
              else if (_bills.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          color: AppTheme.accent, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Belum ada tagihan',
                        style: TextStyle(
                            color: AppTheme.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                GestureDetector(
                  onTap: _showBill,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.receipt_long_rounded,
                            color: AppTheme.primary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Tagihan: ${CurrencyHelper.formatIDR(_billTotal)}',
                          style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppTheme.primary, size: 18),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),

              // Tombol aksi
              Row(
                children: [
                  if (_bills.isNotEmpty)
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accent,
                          minimumSize: const Size(0, 50),
                        ),
                        onPressed: _showBill,
                        child: const Text('Lihat Tagihan',
                            style:
                                TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  if (_bills.isNotEmpty) const SizedBox(width: 12),
                  Expanded(
                    flex: _bills.isEmpty ? 2 : 1,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _closing
                            ? AppTheme.textSecondary
                            : AppTheme.danger,
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: _closing ? null : _closeSession,
                      child: _closing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Tutup Sesi',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
