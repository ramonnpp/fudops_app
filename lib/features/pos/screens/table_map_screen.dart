import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/staff_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
import '../../../services/table_service.dart';
import '../../../services/table_session_service.dart';
import '../../../services/pos_service.dart';
import '../widgets/open_table_session_dialog.dart';
import '../widgets/table_session_detail_dialog.dart';
import '../widgets/realistic_table_widget.dart';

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
  // tableId -> total tagihan belum lunas
  final Map<int, num> _openBillTotal = {};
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
      // Meja terisi/billing → buka detail sesi (QR + tagihan + tutup sesi)
      final session = _sessions[table.id];
      if (session == null) return;
      final result = await showDialog<bool>(
        context: context,
        builder: (_) => TableSessionDetailDialog(
          table: table,
          session: session,
          staff: widget.staff,
        ),
      );
      if (result == true) _loadTables();
    }
  }

  @override
  void dispose() {
    _tableSub?.cancel();
    super.dispose();
  }

  String _statusLabel(TableModel t) {
    if (t.isBilling) return 'Minta Tagihan';
    if (t.isOccupied) return 'Terisi';
    return 'Kosong';
  }

  String _durationStr(DateTime start) {
    final d = DateTime.now().difference(start);
    if (d.inHours > 0) {
      return '${d.inHours}j ${d.inMinutes % 60}m';
    }
    return '${d.inMinutes}m';
  }

  // Legenda status: dipindah dari AppBar ke body agar tidak overflow di HP
  Widget _buildLegend() {
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          item(AppTheme.success, 'Kosong'),
          item(AppTheme.primary, 'Terisi'),
          item(AppTheme.danger, 'Billing'),
        ],
      ),
    );
  }

  Widget _buildTableCard(TableModel table) {
    final session = _sessions[table.id];
    final billTotal = _openBillTotal[table.id];
    final isOccupied = !table.isAvailable;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 170;
        final cardColor = isOccupied
            ? (table.isBilling ? AppTheme.danger : AppTheme.primary)
            : AppTheme.success;

        return InkWell(
          onTap: () => _handleTableTap(table),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOccupied
                    ? cardColor.withValues(alpha: 0.6)
                    : AppTheme.border,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: isOccupied
                      ? cardColor.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: nomor meja + status
                Padding(
                  padding: EdgeInsets.all(isSmall ? 10 : 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: cardColor,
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
                      const SizedBox(width: 6),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOccupied
                                  ? Icons.qr_code_2_rounded
                                  : Icons.circle,
                              size: isOccupied ? 16 : 10,
                              color: cardColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _statusLabel(table),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: cardColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Ilustrasi meja 2D + kursi
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: RealisticTableWidget(
                      capacity: table.capacity,
                      occupied: isOccupied,
                      billing: table.isBilling,
                      tableNumber: table.tableNumber,
                      durationLabel: isOccupied && session != null
                          ? _durationStr(session.openedAt)
                          : null,
                    ),
                  ),
                ),

                // Footer: kapasitas + info sesi + tagihan
                Padding(
                  padding: EdgeInsets.all(isSmall ? 10 : 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.event_seat_rounded,
                                size: 13,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${table.capacity} Kursi',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          if (isOccupied && session != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 13,
                                  color: AppTheme.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _durationStr(session.openedAt),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (isOccupied) ...[
                        const SizedBox(height: 6),
                        Text(
                          _statusLabel(table),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: cardColor,
                          ),
                        ),
                      ],
                      if (billTotal != null && billTotal > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          CurrencyHelper.formatIDR(billTotal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
              ],
            ),
          ),
        );
      },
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
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLegend(),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const minCardWidth = 160.0;
                      const gap = 12.0;
                      final maxWidth = constraints.maxWidth;

                      // Hitung jumlah kolom yang muat, minimal 1
                      var count = ((maxWidth + gap) / (minCardWidth + gap))
                          .floor();
                      if (count < 1) count = 1;

                      final cardWidth = (maxWidth - gap * (count - 1)) / count;

                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: _tables.map((t) {
                          return SizedBox(
                            width: cardWidth,
                            height: 210,
                            child: _buildTableCard(t),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
