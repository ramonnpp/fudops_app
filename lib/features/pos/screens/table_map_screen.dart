import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/staff_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
import '../../../models/order_model.dart';
import '../../../services/table_service.dart';
import '../../../services/table_session_service.dart';
import '../../../services/pos_service.dart';
import '../widgets/open_table_session_dialog.dart';
import '../widgets/checkout_dialog.dart';

class TableMapScreen extends StatefulWidget {
  final StaffModel staff;
  const TableMapScreen({super.key, required this.staff});

  @override
  State<TableMapScreen> createState() => _TableMapScreenState();
}

class _TableMapScreenState extends State<TableMapScreen> {
  final _tableService = TableService();
  final _sessionService = TableSessionService();
  final _posService = PosService();
  StreamSubscription? _tableSub;

  List<TableModel> _tables = [];
  final Map<int, TableSessionModel> _sessions = {};
  final Map<int, num> _openBillTotal =
      {}; // tableId -> total tagihan belum lunas
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTables();
    _subscribeRealtime();
  }

  Future<void> _loadTables() async {
    setState(() => _loading = true);
    try {
      final tables = await _tableService.getTables();
      if (!mounted) return;
      setState(() {
        _tables = tables;
        _error = null;
      });
      _loadSessionsAndBills();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _subscribeRealtime() {
    _tableSub?.cancel();
    _tableSub = _tableService.streamTables().listen(
      (tables) {
        if (!mounted) return;
        setState(() {
          _tables = tables;
          _error = null;
        });
        _loadSessionsAndBills();
      },
      onError: (e) {
        if (mounted) {
          setState(() => _error = e.toString());
        }
      },
    );
  }

  Future<void> _loadSessionsAndBills() async {
    // Muat sesi aktif untuk semua meja terisi
    for (final t in _tables.where((t) => !t.isAvailable)) {
      try {
        final session = await _sessionService.getActiveSessionForTable(t.id);
        if (session != null) {
          _sessions[t.id] = session;
          final bills = await _posService.getOpenBills(tableId: t.id);
          _openBillTotal[t.id] = bills.fold<num>(
            0,
            (sum, o) => sum + o.grandTotal,
          );
        } else {
          _sessions.remove(t.id);
          _openBillTotal.remove(t.id);
        }
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _handleTableTap(TableModel table) async {
    if (table.isAvailable) {
      // Buka sesi baru
      final result = await showDialog<TableSessionModel>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            OpenTableSessionDialog(table: table, staff: widget.staff),
      );
      if (result != null) _loadTables();
    } else {
      // Meja terisi/billing -> buka tagihan
      final bills = await _posService.getOpenBills(tableId: table.id);
      if (!mounted) return;
      if (bills.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada tagihan terbuka di meja ini.'),
          ),
        );
        return;
      }
      // Checkout dialog -> Tahap 4
      await _showBillPreview(context, table, bills);
      _loadTables();
    }
  }

  @override
  void dispose() {
    _tableSub?.cancel();
    super.dispose();
  }

  Color _statusColor(TableModel t) {
    if (t.isBilling) return AppTheme.danger;
    if (t.isOccupied) return AppTheme.primary;
    return AppTheme.success;
  }

  String _statusLabel(TableModel t) {
    if (t.isBilling) return 'Minta Tagihan';
    if (t.isOccupied) return 'Terisi';
    return 'Kosong';
  }

  Widget _buildTableCard(TableModel table) {
    final color = _statusColor(table);
    final session = _sessions[table.id];
    final billTotal = _openBillTotal[table.id];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 170;
        return InkWell(
          onTap: () => _handleTableTap(table),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(isSmall ? 12 : 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        table.tableNumber,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                if (!table.isAvailable && session != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${session.guestCount} tamu • ${_durationStr(session.openedAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                if (!table.isAvailable) ...[
                  const SizedBox(height: 6),
                  Text(
                    _statusLabel(table),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
                if (billTotal != null && billTotal > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    CurrencyHelper.formatIDR(billTotal),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _durationStr(DateTime start) {
    final d = DateTime.now().difference(start);
    if (d.inHours > 0) {
      return '${d.inHours}j ${d.inMinutes % 60}m';
    }
    return '${d.inMinutes}m';
  }

  /// Checkout tagihan meja
  Future<void> _showBillPreview(
    BuildContext context,
    TableModel table,
    List<OrderModel> bills,
  ) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          CheckoutDialog(table: table, bills: bills, staff: widget.staff),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.grid_view_rounded, color: AppTheme.primary),
            SizedBox(width: 10),
            Text('Denah Meja Kasir'),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 10, color: AppTheme.success),
                SizedBox(width: 6),
                Text(
                  'Kosong',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 10),
                Icon(Icons.circle, size: 10, color: AppTheme.primary),
                SizedBox(width: 6),
                Text(
                  'Terisi',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 10),
                Icon(Icons.circle, size: 10, color: AppTheme.danger),
                SizedBox(width: 6),
                Text(
                  'Billing',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _tables.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: AppTheme.danger,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.danger),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadTables,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _tables.isEmpty
          ? const Center(
              child: Text(
                'Belum ada meja terdaftar untuk outlet ini.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: _tables.map(_buildTableCard).toList(),
                  ),
                ],
              ),
            ),
    );
  }
}
