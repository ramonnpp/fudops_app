import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/order_model.dart';
import '../../../services/kitchen_service.dart';

class OrderTicketCard extends StatefulWidget {
  final OrderModel order;
  final String status;
  final String? outletId;
  final VoidCallback onAdvance;

  const OrderTicketCard({
    super.key,
    required this.order,
    required this.status,
    this.outletId,
    required this.onAdvance,
  });

  @override
  State<OrderTicketCard> createState() => _OrderTicketCardState();
}

class _OrderTicketCardState extends State<OrderTicketCard> {
  final _kitchenService = KitchenService();
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic>? _tableInfo;
  bool _itemsLoading = true;

  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _highlight = false;

  @override
  void initState() {
    super.initState();
    _loadItems();
    _startTimer();
  }

  @override
  void didUpdateWidget(OrderTicketCard old) {
    super.didUpdateWidget(old);
    if (old.order.id != widget.order.id) {
      _loadItems();
      _resetTimer();
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    _elapsed = Duration.zero;
    _highlight = false;
    _startTimer();
  }

  void _startTimer() {
    _elapsed = DateTime.now().difference(widget.order.createdAt);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsed += const Duration(seconds: 1);
        if (!_highlight && _elapsed.inSeconds <= 3) {
          _highlight = true;
        } else if (_highlight && _elapsed.inSeconds > 3) {
          _highlight = false;
        }
      });
    });
  }

  Future<void> _loadItems() async {
    setState(() => _itemsLoading = true);
    final items = await _kitchenService.getOrderItems(widget.order.id);
    if (!mounted) return;
    setState(() {
      _items = items;
      _itemsLoading = false;
    });
    if (widget.order.tableId != null) {
      final table = await _kitchenService.getTableInfo(widget.order.tableId!);
      if (mounted) setState(() => _tableInfo = table);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Color get _slaColor {
    final mins = _elapsed.inMinutes;
    if (mins < 10) return AppTheme.success;
    if (mins < 15) return const Color(0xFFFACC15);
    return AppTheme.danger;
  }

  String get _slaLabel {
    final m = _elapsed.inMinutes;
    final s = _elapsed.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get _sourceBadge {
    if (widget.order.isFromQr) {
      final tableNum =
          _tableInfo?['table_number'] ?? widget.order.tableId?.toString() ?? '?';
      return 'QR • MEJA $tableNum';
    }
    switch (widget.order.orderType) {
      case 'take_away':
        return 'KASIR • TAKEAWAY';
      case 'delivery':
        return 'KASIR • DELIVERY';
      default:
        return 'KASIR • DINE IN';
    }
  }

  Color get _sourceBadgeColor =>
      widget.order.isFromQr ? AppTheme.accent : AppTheme.primary;

  @override
  Widget build(BuildContext context) {
    final isReady = widget.status == 'ready';
    final isPending = widget.status == 'pending';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kdsSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _highlight
              ? AppTheme.accent
              : (isReady
                  ? AppTheme.success.withValues(alpha: 0.4)
                  : kdsBorder),
          width: _highlight ? 2 : 1,
        ),
        boxShadow: _highlight
            ? [
                BoxShadow(
                  color: AppTheme.accent.withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header badge + timer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _sourceBadgeColor.withValues(alpha: 0.12),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: _sourceBadgeColor,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    _sourceBadge,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.order.invoiceNumber,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: Colors.white.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _slaColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: _slaColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _slaLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _slaColor,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Items
          if (_itemsLoading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                '(tidak ada item)',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                  fontSize: 12,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in _items) _buildItemRow(item),
                  for (final item in _items)
                    if (_itemNotes(item).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 18, bottom: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.subdirectory_arrow_right,
                              size: 12,
                              color: Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _itemNotes(item),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFF59E0B),
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),

          // Tombol aksi
          if (!isReady)
            Padding(
              padding: const EdgeInsets.all(8),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isPending ? AppTheme.primary : AppTheme.success,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: widget.onAdvance,
                child: Text(
                  isPending ? 'MULAI MASAK' : 'SIAP DISAJI',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.success,
                  minimumSize: const Size(0, 32),
                  side:
                      BorderSide(color: AppTheme.success.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: widget.onAdvance,
                child: const Text(
                  'Selesai Disaji',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemRow(Map<String, dynamic> item) {
    final qty = item['quantity'] as int? ?? 1;
    final name = item['menu_name'] as String? ?? '?';

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              '$qty',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.accent,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name.toUpperCase(),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _itemNotes(Map<String, dynamic> item) {
    final n = item['notes'];
    if (n == null || n.toString().trim().isEmpty) return '';
    return n.toString();
  }
}

const kdsSurface = Color(0xFF1E293B);
const kdsBorder = Color(0xFF334155);
