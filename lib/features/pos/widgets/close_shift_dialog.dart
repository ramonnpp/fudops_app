import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/shift_model.dart';
import '../../../services/shift_service.dart';
import '../../../services/pos_service.dart';

class CloseShiftDialog extends StatefulWidget {
  final ShiftModel shift;
  const CloseShiftDialog({super.key, required this.shift});

  @override
  State<CloseShiftDialog> createState() => _CloseShiftDialogState();
}

class _CloseShiftDialogState extends State<CloseShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  final _actualController = TextEditingController();
  final _notesController = TextEditingController();
  final _shiftService = ShiftService();
  final _posService = PosService();

  bool _loading = true;
  bool _closing = false;
  String? _error;

  num _totalCash = 0;
  num _totalQris = 0;
  num _totalDebit = 0;
  num _expectedCash = 0;

  // Breakdown penjualan
  num _totalSubtotal = 0;
  num _totalDiscount = 0;
  num _totalTax = 0;
  num _totalService = 0;
  num? _actualCash;
  num get _difference {
    if (_actualCash == null) return 0;
    return _actualCash! - _expectedCash;
  }

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() => _loading = true);
    try {
      // Order dengan shift_id ter-set (manual POS / kasir)
      final orders = await _posService.getOrdersByShift(widget.shift.id);

      // Order QR guest — tidak punya shift_id, jadi perlu query terpisah
      // Ambil semua order QR guest yang SUDAH DIBAYAR dalam rentang shift ini
      final openedAt = widget.shift.openedAt;
      final qrRows = await Supabase.instance.client
          .from('orders')
          .select()
          .eq('order_source', 'qr_guest')
          .eq('payment_status', 'paid')
          .filter('shift_id', 'is', 'null')
          .gte('created_at', openedAt.toIso8601String());
      final qrOrders = List<Map<String, dynamic>>.from(
          (qrRows as List).map((r) => Map<String, dynamic>.from(r)));

      // Gabung: OrderModel (kasir) + Map (QR guest)
      final orderMaps = orders
          .map((o) => {
                'payment_method': o.paymentMethod,
                'grand_total': o.grandTotal,
                'subtotal': o.subtotal,
                'tax_amount': o.taxAmount,
                'service_charge_amount': o.serviceChargeAmount,
                'discount_amount': o.discountAmount,
              } as Map<String, dynamic>)
          .toList();

      setState(() {
        for (final o in [...orderMaps, ...qrOrders]) {
          switch (o['payment_method'] as String?) {
            case 'cash':
              _totalCash += (o['grand_total'] as num?) ?? 0;
              break;
            case 'qris':
              _totalQris += (o['grand_total'] as num?) ?? 0;
              break;
            case 'debit':
            case 'transfer':
              _totalDebit += (o['grand_total'] as num?) ?? 0;
          }
          // Accumulate breakdown
          _totalSubtotal += (o['subtotal'] as num?) ?? 0;
          _totalDiscount += (o['discount_amount'] as num?) ?? 0;
          _totalTax += (o['tax_amount'] as num?) ?? 0;
          _totalService += (o['service_charge_amount'] as num?) ?? 0;
        }
        _expectedCash = _totalCash + widget.shift.openingCash;
      });
    } catch (e) {
      try {
        _expectedCash = await _shiftService.calcExpectedCash(widget.shift.id);
        _totalCash =
            (_expectedCash - widget.shift.openingCash).clamp(0, 999999999999999);
      } catch (_) {
        _expectedCash = widget.shift.openingCash;
      }
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleClose() async {
    if (!_formKey.currentState!.validate()) return;
    if (_difference != 0 && _notesController.text.trim().isEmpty) {
      setState(() => _error = 'Wajib mengisi catatan alasan selisih kas');
      return;
    }
    setState(() {
      _closing = true;
      _error = null;
    });
    try {
      await _shiftService.closeShift(
        shiftId: widget.shift.id,
        actualCash: _actualCash ?? 0,
        expectedCash: _expectedCash,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  String get _differenceLabel {
    if (_actualCash == null) return '-';
    if (_difference >= 0) return 'Over: +${CurrencyHelper.formatIDR(_difference)}';
    return 'Short: ${CurrencyHelper.formatIDR(_difference.abs())}';
  }

  Color get _differenceColor {
    if (_actualCash == null) return AppTheme.textSecondary;
    return _difference >= 0 ? AppTheme.success : AppTheme.danger;
  }

  @override
  void dispose() {
    _actualController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: AppTheme.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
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
                        Icons.lock_clock_rounded,
                        color: AppTheme.accent,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tutup Shift Kasir',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Rekonsiliasi uang fisik di laci',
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
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  if (_difference != 0) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.accent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: AppTheme.accent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Ada selisih ${_difference >= 0 ? 'Over' : 'Short'} Rp ${CurrencyHelper.formatIDR(_difference.abs())} — catatan wajib diisi',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummaryRow(
                            'Modal Awal Laci',
                            CurrencyHelper.formatIDR(widget.shift.openingCash),
                            Icons.payments_rounded,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Divider(height: 1),
                          ),
                          _buildSummaryRow(
                            'Total Penjualan (Subtotal)',
                            CurrencyHelper.formatIDR(_totalSubtotal),
                            Icons.receipt_long_rounded,
                          ),
                          if (_totalDiscount > 0)
                            _buildSummaryRow(
                              'Total Diskon',
                              '- ${CurrencyHelper.formatIDR(_totalDiscount)}',
                              Icons.local_offer_rounded,
                              valueColor: AppTheme.danger,
                            ),
                          if (_totalService > 0)
                            _buildSummaryRow(
                              'Total Service Charge',
                              CurrencyHelper.formatIDR(_totalService),
                              Icons.room_service_rounded,
                            ),
                          if (_totalTax > 0)
                            _buildSummaryRow(
                              'Total Pajak (PB1)',
                              CurrencyHelper.formatIDR(_totalTax),
                              Icons.receipt_rounded,
                            ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Divider(height: 1),
                          ),
                          _buildSummaryRow(
                            'Total Penjualan Tunai',
                            CurrencyHelper.formatIDR(_totalCash),
                            Icons.payments_rounded,
                          ),
                          _buildSummaryRow(
                            'Total QRIS',
                            CurrencyHelper.formatIDR(_totalQris),
                            Icons.qr_code_rounded,
                          ),
                          _buildSummaryRow(
                            'Total Debit / Transfer',
                            CurrencyHelper.formatIDR(_totalDebit),
                            Icons.credit_card_rounded,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.primary.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Kas di Laci (Seharusnya)',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  CurrencyHelper.formatIDR(_expectedCash),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _actualController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                            onChanged: (value) => setState(() {
                              _actualCash = num.tryParse(
                                value.replaceAll(RegExp(r'[^0-9]'), ''),
                              );
                            }),
                            decoration: const InputDecoration(
                              labelText: 'Uang Fisik Aktual di Laci',
                              prefixText: 'Rp ',
                              prefixStyle: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Mohon isi jumlah uang fisik di laci'
                                    : null,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: _differenceColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Selisih Kas',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _differenceLabel,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: _differenceColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_difference != 0) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _notesController,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Catatan Alasan Selisih (Wajib)',
                                hintText: 'Contoh: uang tertukar, salah kembalian, dll.',
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              style: const TextStyle(
                                color: AppTheme.danger,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _closing
                            ? null
                            : () => Navigator.pop(context),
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
                        onPressed: _loading || _closing
                            ? null
                            : _handleClose,
                        child: _closing
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Tutup Shift Kasir'),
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
  }

  Widget _buildSummaryRow(
    String label,
    String value,
    IconData icon, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
