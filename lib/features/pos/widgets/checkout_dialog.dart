import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/utils/rupiah_input_formatter.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/cart_item_model.dart';
import '../../../models/order_item_model.dart';
import '../../../models/order_model.dart';
import '../../../models/staff_model.dart';
import '../../../models/table_model.dart';
import '../../../services/pos_service.dart';
import '../../../services/table_session_service.dart';
import '../../../services/table_service.dart';

class CheckoutDialog extends StatefulWidget {
  final TableModel? table;
  final List<OrderModel> bills;
  final StaffModel staff;
  final List<CartItemModel>? cartItems;
  final String? orderType;
  final int? shiftId;
  final VoidCallback? onPaymentSuccess;

  const CheckoutDialog({
    super.key,
    this.table,
    this.bills = const [],
    required this.staff,
    this.cartItems,
    this.orderType,
    this.shiftId,
    this.onPaymentSuccess,
  });

  @override
  State<CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<CheckoutDialog> {
  final _posService = PosService();
  final _sessionService = TableSessionService();
  final _tableService = TableService();

  String _paymentMethod = 'cash';
  final _cashReceivedController = TextEditingController();
  final _discountNominalController = TextEditingController();
  final _bankRefController = TextEditingController();
  num? _cashReceived;
  num _discountPercent = 0;
  num _taxPercent = 10;
  num _servicePercent = 0;
  bool _loading = false;
  String? _error;

  // Rincian item per tagihan: orderId -> items
  Map<String, List<OrderItemModel>> _itemsByOrder = {};
  bool _loadingItems = true;

  bool get _isManualOrder =>
      widget.cartItems != null &&
      widget.cartItems!.isNotEmpty &&
      widget.bills.isEmpty;

  num get _subtotal {
    if (_isManualOrder) {
      return widget.cartItems!.fold<num>(0, (sum, i) => sum + i.subtotal);
    }
    return widget.bills.fold(0, (sum, b) => sum + b.grandTotal);
  }

  num get _discountAmount {
    final nominal =
        num.tryParse(_discountNominalController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (nominal > 0) return nominal;
    return (_subtotal * _discountPercent / 100).floor();
  }

  num get _taxAmount =>
      ((_subtotal - _discountAmount) * _taxPercent / 100).round();

  num get _serviceAmount =>
      ((_subtotal - _discountAmount) * _servicePercent / 100).round();

  num get _grandTotal => _subtotal - _discountAmount + _taxAmount + _serviceAmount;

  num get _change =>
      (_cashReceived ?? 0) > _grandTotal ? (_cashReceived ?? 0) - _grandTotal : 0;

  @override
  void initState() {
    super.initState();
    _cashReceivedController.addListener(() {
      setState(() {
        _cashReceived = num.tryParse(
          _cashReceivedController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        );
      });
    });
    _discountNominalController.addListener(() => setState(() {}));
    _loadOrderItems();
  }

  Future<void> _loadOrderItems() async {
    if (_isManualOrder) {
      // Manual order: item langsung dari keranjang
      setState(() => _loadingItems = false);
      return;
    }
    try {
      final result = <String, List<OrderItemModel>>{};
      for (final bill in widget.bills) {
        result[bill.id] = await _posService.getOrderItems(bill.id);
      }
      if (!mounted) return;
      setState(() {
        _itemsByOrder = result;
        _loadingItems = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingItems = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: AppTheme.surface,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 14),
              Expanded(child: SingleChildScrollView(child: _buildBody())),
              const Divider(height: 24),
              _buildSummary(),
              const SizedBox(height: 12),
              _buildActionBar(),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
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
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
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
                widget.table != null
                    ? 'Checkout Meja ${widget.table!.tableNumber}'
                    : 'Checkout Pesanan',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Text(
                '${widget.bills.length} tagihan • Kasir: ${widget.staff.name}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildOrderDetails(),
        const SizedBox(height: 14),
        Text(
          'Metode Pembayaran',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildMethodChip('cash', Icons.payments_rounded, 'Tunai'),
            const SizedBox(width: 8),
            _buildMethodChip('qris', Icons.qr_code_rounded, 'QRIS'),
            const SizedBox(width: 8),
            _buildMethodChip('debit', Icons.credit_card_rounded, 'Debit'),
          ],
        ),
        const SizedBox(height: 14),
        if (_paymentMethod == 'cash')
          _buildCashPanel()
        else if (_paymentMethod == 'qris')
          _buildQrisPanel()
        else
          _buildDebitPanel(),
        const SizedBox(height: 14),
        _buildDiscountPanel(),
      ],
    );
  }

  Widget _buildOrderDetails() {
    // Manual order: pakai item dari keranjang
    final manualItems = _isManualOrder ? (widget.cartItems ?? []) : null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Rincian Pesanan',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          if (manualItems != null)
            _buildItemList(
              manualItems.map((i) => (
                orderId: '',
                name: i.product.name,
                qty: i.quantity,
                price: i.unitPrice,
                notes: i.notes,
              )),
            )
          else if (_loadingItems)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (widget.bills.isEmpty)
            const Text(
              'Tidak ada pesanan.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            )
          else
            for (final bill in widget.bills) ...[
              _buildBillCard(bill),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _buildBillCard(OrderModel bill) {
    final items = _itemsByOrder[bill.id] ?? [];
    final itemsWidget = items.isEmpty
        ? const Text(
            'Tidak ada item.',
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
          )
        : _buildItemList(items.map((i) => (
            orderId: i.orderId,
            name: i.menuName,
            qty: i.quantity,
            price: i.unitPrice,
            notes: i.notes,
          )));
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            bill.invoiceNumber,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          itemsWidget,
        ],
      ),
    );
  }

  Widget _buildItemList(
    Iterable<({String orderId, String name, int qty, num price, String? notes})>
        items,
  ) {
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.qty}×',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (item.notes != null && item.notes!.isNotEmpty)
                        Text(
                          item.notes!,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  CurrencyHelper.formatIDR(item.price * item.qty),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMethodChip(String method, IconData icon, String label) {
    final selected = _paymentMethod == method;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _paymentMethod = method),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primary : AppTheme.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? Colors.white : AppTheme.textSecondary,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCashPanel() {
    const quickCash = [20000, 50000, 100000, 150000];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _cashReceivedController,
          keyboardType: TextInputType.number,
          inputFormatters: [RupiahInputFormatter()],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(
            labelText: 'Uang Diterima',
            prefixText: 'Rp ',
            prefixStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _quickCashChip('Uang Pas', _grandTotal),
            for (final nominal in quickCash)
              _quickCashChip(CurrencyHelper.formatIDR(nominal), nominal),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Kembalian',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              Text(
                CurrencyHelper.formatIDR(_change),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: AppTheme.success),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickCashChip(String label, num value) {
    final selected = (_cashReceived ?? 0) == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.primary,
      backgroundColor: AppTheme.background,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      onSelected: (_) {
        _cashReceivedController.text = value.toString();
      },
    );
  }

  Widget _buildQrisPanel() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              QrImageView(
                data: 'https://fudops.app/qris/${widget.staff.id}',
                version: QrVersions.auto,
                size: 160,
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
              const SizedBox(height: 8),
              Text(
                CurrencyHelper.formatIDR(_grandTotal),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Minta tamu scan QRIS dari aplikasi bank/e-wallet mereka, lalu konfirmasi pelunasan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDebitPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _bankRefController,
          decoration: const InputDecoration(
            labelText: 'Referensi / Catatan Bank (opsional)',
            hintText: 'Contoh: BCA 0000 tanpa potongan',
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Total ditagihkan via mesin EDC / transfer manual.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _buildDiscountPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Diskon & Pajak',
              style:
                  TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _discountNominalController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Diskon (Rp)',
                    prefixText: 'Rp ',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<num>(
                  // ignore: deprecated_member_use
                  value: _discountPercent == 0 &&
                          _discountNominalController.text.isEmpty
                      ? 0
                      : _discountPercent,
                  decoration: const InputDecoration(labelText: 'Diskon (%)'),
                  items: [
                    for (final p in const <num>[0, 5, 10, 15, 20])
                      DropdownMenuItem(value: p, child: Text('$p%')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _discountPercent = v ?? 0;
                      _discountNominalController.clear();
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<num>(
                  // ignore: deprecated_member_use
                  value: _taxPercent,
                  decoration: const InputDecoration(labelText: 'Pajak PB1'),
                  items: [
                    for (final p in const <num>[0, 10, 12])
                      DropdownMenuItem(value: p, child: Text('$p%')),
                  ],
                  onChanged: (v) => setState(() => _taxPercent = v ?? 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<num>(
                  // ignore: deprecated_member_use
                  value: _servicePercent,
                  decoration: const InputDecoration(labelText: 'Service Charge'),
                  items: [
                    for (final p in const <num>[0, 5, 10])
                      DropdownMenuItem(value: p, child: Text('$p%')),
                  ],
                  onChanged: (v) => setState(() => _servicePercent = v ?? 0),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _summaryRow('Subtotal', CurrencyHelper.formatIDR(_subtotal)),
        if (_discountAmount > 0)
          _summaryRow(
            'Diskon',
            '- ${CurrencyHelper.formatIDR(_discountAmount)}',
            color: AppTheme.danger,
          ),
        if (_taxAmount > 0)
          _summaryRow('PB1 ($_taxPercent%)', CurrencyHelper.formatIDR(_taxAmount)),
        if (_serviceAmount > 0)
          _summaryRow('Service ($_servicePercent%)',
              CurrencyHelper.formatIDR(_serviceAmount)),
        const Divider(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Total Bayar',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              CurrencyHelper.formatIDR(_grandTotal),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summaryRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 13, color: AppTheme.textSecondary)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar() {
    final canPay = _paymentMethod != 'cash' || (_cashReceived ?? 0) >= _grandTotal;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _loading ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.success,
              minimumSize: const Size(0, 54),
            ),
            onPressed: (_loading || !canPay) ? null : _processPayment,
            child: _loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: Colors.white),
                  )
                : Text(
                    'Bayar ${CurrencyHelper.formatIDR(_grandTotal)}',
                    style: const TextStyle(fontSize: 15),
                  ),
          ),
        ),
      ],
    );
  }

  /// Proses pembayaran.
  /// - Manual order: create order + items DI DB BARU setelah bayar dikonfirmasi
  ///   (deferred save). Batal = tidak ada data masuk DB, keranjang tetap utuh.
  /// - Table order: langsung update payment status ke 'paid'.
  Future<void> _processPayment() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<OrderModel> ordersToPay;

      if (_isManualOrder) {
        // DEFERRED SAVE: simpan ke DB sekarang (saat bayar dikonfirmasi)
        final invoice = 'INV-${DateTime.now().millisecondsSinceEpoch}';
        final order = await _posService.createOrder(
          invoiceNumber: invoice,
          orderType: widget.orderType ?? 'dine_in',
          orderSource: 'pos',
          staffId: widget.staff.id,
          shiftId: widget.shiftId,
          items: widget.cartItems!.map((i) => OrderItemModel(
                orderId: '',
                menuId: i.product.id,
                menuName: i.product.name,
                quantity: i.quantity,
                unitPrice: i.product.price,
                notes: i.notes,
              )).toList(),
        );
        ordersToPay = [order];
      } else {
        ordersToPay = widget.bills;
      }

      for (final bill in ordersToPay) {
        await _posService.updatePaymentStatus(
          orderId: bill.id,
          status: 'paid',
          paymentMethod: _paymentMethod,
          cashReceived: _paymentMethod == 'cash' ? _cashReceived : null,
          changeAmount: _paymentMethod == 'cash' ? _change : null,
          subtotal: _subtotal,
          taxAmount: _taxAmount,
          serviceChargeAmount: _serviceAmount,
          discountAmount: _discountAmount,
          grandTotal: _grandTotal,
        );
      }

      if (!_isManualOrder && widget.table != null) {
        final session =
            await _sessionService.getActiveSessionForTable(widget.table!.id);
        if (session != null) {
          await _sessionService.closeSession(session.id);
        }
        await _tableService.setAvailable(widget.table!.id);
      }

      // Notifikasi sukses + callback ke POS untuk kosongkan keranjang
      widget.onPaymentSuccess?.call();

      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Pembayaran berhasil.',
        type: AppToastType.success,
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _cashReceivedController.dispose();
    _discountNominalController.dispose();
    _bankRefController.dispose();
    super.dispose();
  }
}
