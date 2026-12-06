import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../services/guest_service.dart';

class GuestOrderTrackerSheet extends StatefulWidget {
  final String tableSessionId;
  final String sessionToken;
  const GuestOrderTrackerSheet({
    super.key,
    required this.tableSessionId,
    required this.sessionToken,
  });

  @override
  State<GuestOrderTrackerSheet> createState() => _GuestOrderTrackerSheetState();
}

class _GuestOrderTrackerSheetState extends State<GuestOrderTrackerSheet> {
  final _guestService = GuestService();
  StreamSubscription? _sub;
  List<Map<String, dynamic>> _orders = [];
  final Map<String, List<Map<String, dynamic>>> _orderItems = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialOrders();
    _subscribeOrders();
  }

  Future<void> _loadInitialOrders() async {
    try {
      final rows = await _guestService.supabase
          .from('orders')
          .select()
          .eq('table_session_id', widget.tableSessionId)
          .eq('order_source', 'qr_guest');
      if (!mounted) return;

      final orders = List<Map<String, dynamic>>.from(rows);
      // Fetch items untuk setiap order
      for (final order in orders) {
        final items = await _guestService.getOrderItems(order['id'] as String);
        _orderItems[order['id'] as String] = items;
      }

      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Gagal load riwayat: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _subscribeOrders() {
    _sub = _guestService
        .streamSessionOrders(widget.tableSessionId)
        .listen((orders) async {
      if (!mounted) return;

      // Fetch items untuk order baru
      for (final order in orders) {
        final orderId = order['id'] as String;
        if (!_orderItems.containsKey(orderId)) {
          final items = await _guestService.getOrderItems(orderId);
          _orderItems[orderId] = items;
        }
      }

      setState(() => _orders = orders);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Menunggu Konfirmasi';
      case 'cooking':
        return 'Sedang Dimasak';
      case 'ready':
        return 'Selesai dimasak, menunggu diantar';
      case 'served':
        return 'Selesai diantar';
      case 'cancelled':
        return 'Pesanan Dibatalkan';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return AppTheme.accent;
      case 'cooking':
        return AppTheme.primary;
      case 'ready':
        return AppTheme.success;
      case 'served':
        return Colors.grey;
      case 'cancelled':
        return AppTheme.danger;
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.hourglass_empty_rounded;
      case 'cooking':
        return Icons.restaurant_rounded;
      case 'ready':
        return Icons.check_circle_rounded;
      case 'served':
        return Icons.delivery_dining_rounded;
      case 'cancelled':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _timeLabel(String? createdAt) {
    if (createdAt == null) return '';
    final dt = DateTime.tryParse(createdAt.toString());
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m lalu';
    return '${diff.inHours}h lalu';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.receipt_long_rounded,
                      color: AppTheme.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('Pesanan Saya',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(width: 8),
                          if (!_loading && _orders.any((o) => o['kitchen_status'] == 'ready'))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.success,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${_orders.where((o) => o['kitchen_status'] == 'ready').length} siap diantar',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                        ],
                      ),
                      if (!_loading)
                        Text(
                          '${_orders.length} pesanan • ${CurrencyHelper.formatIDR(_orders.fold<num>(0, (sum, o) => sum + ((o['grand_total'] as num?) ?? 0)))}',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textSecondary),
                        )
                      else
                        const Text('Memuat...',
                            style: TextStyle(
                                fontSize: 12, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _orders.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.receipt_outlined,
                                size: 48, color: AppTheme.border),
                            const SizedBox(height: 12),
                            const Text('Belum ada pesanan',
                                style: TextStyle(color: AppTheme.textSecondary)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _orders.length,
                        itemBuilder: (ctx, i) => _buildOrderCard(_orders[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final status = order['kitchen_status'] as String? ?? 'pending';
    final grandTotal = (order['grand_total'] as num?) ?? 0;
    final invoice = order['invoice_number'] as String? ?? '';
    final createdAt = order['created_at'] as String?;
    final orderId = order['id'] as String;
    final items = _orderItems[orderId] ?? [];

    // Nama makanan di header: "2x Nasi Goreng, 1x Es Kopi"
    final itemNames = items.isNotEmpty
        ? items
            .map((it) => '${it['quantity'] ?? 1}x ${it['menu_name'] ?? ''}')
            .join(', ')
        : invoice;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: (status == 'cooking' || status == 'served')
            ? Colors.grey.shade100
            : AppTheme.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: status + invoice + time
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(_statusIcon(status),
                      color: _statusColor(status), size: 16),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(itemNames,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(_timeLabel(createdAt),
                          style: const TextStyle(
                              fontSize: 11, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(status),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _statusColor(status),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Daftar item pesanan
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  ...items.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${item['quantity'] ?? 1}x',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primary),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item['menu_name'] ?? '',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textPrimary),
                              ),
                            ),
                            if ((item['item_status'] as String?) == 'ready')
                              const Icon(Icons.check_circle,
                                  size: 14, color: AppTheme.success),
                          ],
                        ),
                      )),
                  const SizedBox(height: 4),
                ],
              ),
            ),

          // Total
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'Total: ${CurrencyHelper.formatIDR(grandTotal)}',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary)),
          ),
        ],
      ),
    );
  }
}
