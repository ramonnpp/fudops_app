import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/sales_report_model.dart';
import '../../../models/staff_model.dart';
import '../../../services/export_share_service.dart';
import '../../../services/report_exporter.dart';
import '../../../services/reports_service.dart';
import '../widgets/daily_revenue_chart.dart';

/// Sprint 4 #6 — Dashboard Analitik & Laporan (#7 ekspor CSV/PDF).
class BackofficeDashboardScreen extends StatefulWidget {
  final StaffModel staff;
  final ReportsApi? service;

  /// Opsional — untuk injeksi fake pada pengujian.
  final ExportShareApi? shareService;
  const BackofficeDashboardScreen({
    super.key,
    required this.staff,
    this.service,
    this.shareService,
  });

  @override
  State<BackofficeDashboardScreen> createState() =>
      _BackofficeDashboardScreenState();
}

enum _Period { today, yesterday, last7, thisMonth, custom }

class _BackofficeDashboardScreenState extends State<BackofficeDashboardScreen> {
  late final ReportsApi _service;
  late final ExportShareApi _share;

  _Period _period = _Period.today;
  DateTime _customFrom = DateTime.now();
  DateTime _customTo = DateTime.now();

  SalesReport? _report;
  bool _loading = true;
  String? _error;
  bool _exporting = false;

  bool get _canView =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ReportsService();
    _share = widget.shareService ?? ExportShareService();
    _load();
  }

  (DateTime, DateTime) get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_period) {
      case _Period.today:
        return (today, today);
      case _Period.yesterday:
        final y = today.subtract(const Duration(days: 1));
        return (y, y);
      case _Period.last7:
        return (today.subtract(const Duration(days: 6)), today);
      case _Period.thisMonth:
        return (DateTime(now.year, now.month, 1), today);
      case _Period.custom:
        return (_customFrom, _customTo);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (from, to) = _range;
      final report = await _service.getReport(from: from, to: to);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _customFrom, end: _customTo),
    );
    if (picked == null) return;
    setState(() {
      _customFrom = picked.start;
      _customTo = picked.end;
      _period = _Period.custom;
    });
    _load();
  }

  void _setPeriod(_Period p) {
    setState(() => _period = p);
    _load();
  }

  String _dateRangeLabel() {
    final (from, to) = _range;
    String d(DateTime x) =>
        '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}';
    if (from.year == to.year && from.month == to.month && from.day == to.day) {
      return d(from);
    }
    return '${d(from)} – ${d(to)}';
  }

  @override
  Widget build(BuildContext context) {
    if (!_canView) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dashboard')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hanya Manajer / Admin yang dapat melihat laporan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Dashboard & Laporan'),
        actions: [
          IconButton(
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.share_rounded),
            tooltip: 'Ekspor Laporan',
            onPressed: (_loading || _exporting || _report == null)
                ? null
                : _showExportOptions,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPeriodBar(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildError()
                    : _buildReport(_report!),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodBar() {
    Widget chip(String label, _Period p, {VoidCallback? override}) {
      final active = _period == p;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(label),
          selected: active,
          showCheckmark: false,
          selectedColor: AppTheme.primary,
          backgroundColor: AppTheme.surface,
          labelStyle: TextStyle(
            fontSize: 12.5,
            color: active ? Colors.white : AppTheme.textSecondary,
            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
                color: active ? AppTheme.primary : AppTheme.border),
          ),
          onSelected: (_) => override != null ? override() : _setPeriod(p),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            children: [
              chip('Hari Ini', _Period.today),
              chip('Kemarin', _Period.yesterday),
              chip('7 Hari', _Period.last7),
              chip('Bulan Ini', _Period.thisMonth),
              chip(
                _period == _Period.custom ? 'Kustom' : 'Pilih Tanggal',
                _Period.custom,
                override: _pickCustomRange,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_rounded,
                  size: 13, color: AppTheme.textSecondary),
              const SizedBox(width: 6),
              Text(
                _dateRangeLabel(),
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showExportOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.description_rounded,
                  color: AppTheme.success),
              title: const Text('Ekspor CSV'),
              subtitle: const Text('Untuk Excel / Google Sheets'),
              onTap: () => Navigator.pop(ctx, 'csv'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded,
                  color: AppTheme.danger),
              title: const Text('Ekspor PDF'),
              subtitle: const Text('Laporan siap cetak / kirim'),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null) return;
    await _export(choice);
  }

  Future<void> _export(String format) async {
    final r = _report;
    if (r == null) return;
    setState(() => _exporting = true);
    try {
      final filenameBase = _fileBaseName(r);
      if (format == 'csv') {
        final csv = ReportExporter.buildCsv(r);
        final bytes = Uint8List.fromList(utf8.encode(csv));
        await _share.saveAndShare(
          bytes: bytes,
          fileName: '$filenameBase.csv',
          mimeType: 'text/csv',
          subject: 'Laporan Penjualan FudOps',
        );
      } else {
        final bytes = await ReportExporter.buildPdf(
          r,
          outletName: widget.staff.name, // fallback; bisa diganti nama outlet
        );
        await _share.saveAndShare(
          bytes: bytes,
          fileName: '$filenameBase.pdf',
          mimeType: 'application/pdf',
          subject: 'Laporan Penjualan FudOps',
        );
      }
      if (!mounted) return;
      AppToast.show(context,
          message: 'Laporan ${format.toUpperCase()} siap dibagikan.',
          type: AppToastType.success);
    } catch (e) {
      if (mounted) {
        AppAlert.show(
          context: context,
          type: AppAlertType.error,
          title: 'Gagal ekspor',
          message: e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _fileBaseName(SalesReport r) {
    String d(DateTime x) =>
        '${x.year}${x.month.toString().padLeft(2, '0')}${x.day.toString().padLeft(2, '0')}';
    if (r.from.year == r.to.year &&
        r.from.month == r.to.month &&
        r.from.day == r.to.day) {
      return 'Laporan-FudOps-${d(r.from)}';
    }
    return 'Laporan-FudOps-${d(r.from)}_${d(r.to)}';
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                color: AppTheme.danger, size: 48),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, maxLines: 4),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }

  Widget _buildReport(SalesReport r) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kpiGrid(r),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Tren Omzet Harian',
          icon: Icons.show_chart_rounded,
          child: DailyRevenueChart(points: r.dailyTrend),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Kanal Order',
          icon: Icons.call_split_rounded,
          child: Row(
            children: [
              Expanded(
                child: _channelTile(
                  'QR Self-Order',
                  r.qrOrders,
                  r.qrRevenue,
                  AppTheme.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _channelTile(
                  'Input Kasir',
                  r.posOrders,
                  r.posRevenue,
                  AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Metode Pembayaran',
          icon: Icons.payments_rounded,
          child: _paymentBreakdown(r.paymentBreakdown),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Menu Terlaris',
          icon: Icons.local_fire_department_rounded,
          child: r.bestSellers.isEmpty
              ? _emptyRow('Belum ada penjualan pada periode ini.')
              : Column(
                  children: [
                    for (int i = 0; i < r.bestSellers.length; i++)
                      _bestSellerRow(i + 1, r.bestSellers[i]),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Rekap Shift Kasir',
          icon: Icons.lock_clock_rounded,
          child: r.shifts.isEmpty
              ? _emptyRow('Belum ada shift ditutup pada periode ini.')
              : Column(
                  children: [
                    for (final s in r.shifts) _shiftRow(s),
                  ],
                ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _kpiGrid(SalesReport r) {
    final cards = [
      _KpiData('Omzet', CurrencyHelper.formatIDR(r.grossRevenue),
          Icons.trending_up_rounded, AppTheme.success),
      _KpiData('Transaksi', '${r.totalOrders}',
          Icons.receipt_long_rounded, AppTheme.primary),
      _KpiData('Rata-rata', CurrencyHelper.formatIDR(r.averageOrderValue),
          Icons.calculate_rounded, const Color(0xFF0284C7)),
      _KpiData('Diskon', CurrencyHelper.formatIDR(r.totalDiscount),
          Icons.local_offer_rounded, AppTheme.danger),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth >= 420;
        final w = twoCol
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final c in cards)
              SizedBox(width: w, child: _kpiCard(c)),
          ],
        );
      },
    );
  }

  Widget _kpiCard(_KpiData d) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: d.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(d.icon, color: d.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.label,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary)),
                const SizedBox(height: 2),
                Text(
                  d.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _channelTile(String label, int count, num revenue, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 6),
          Text('$count order',
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary)),
          Text(
            CurrencyHelper.formatIDR(revenue),
            style: TextStyle(
                fontSize: 14.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _paymentBreakdown(Map<String, num> breakdown) {
    if (breakdown.isEmpty) {
      return _emptyRow('Belum ada pembayaran pada periode ini.');
    }
    final total = breakdown.values.fold<num>(0, (s, v) => s + v);
    const colors = {
      'cash': AppTheme.success,
      'qris': AppTheme.accent,
      'debit': AppTheme.primary,
      'transfer': AppTheme.primary,
    };
    String label(String k) {
      switch (k) {
        case 'cash':
          return 'Tunai';
        case 'qris':
          return 'QRIS';
        case 'debit':
          return 'Debit';
        case 'transfer':
          return 'Transfer';
        default:
          return k[0].toUpperCase() + k.substring(1);
      }
    }

    final keys = breakdown.keys.toList()
      ..sort((a, b) => breakdown[b]!.compareTo(breakdown[a]!));
    return Column(
      children: [
        for (final k in keys) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(label(k),
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(
                  CurrencyHelper.formatIDR(breakdown[k]!),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Text(
                  total > 0
                      ? '${(breakdown[k]! / total * 100).toStringAsFixed(0)}%'
                      : '-',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colors[k] ?? AppTheme.textSecondary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _bestSellerRow(int rank, BestSeller b) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rank <= 3
                  ? AppTheme.accent.withValues(alpha: 0.15)
                  : AppTheme.background,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: rank <= 3 ? AppTheme.accent : AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(b.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Text('${b.quantity} porsi',
              style: const TextStyle(
                  fontSize: 11.5, color: AppTheme.textSecondary)),
          const SizedBox(width: 10),
          Text(CurrencyHelper.formatIDR(b.revenue),
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _shiftRow(ShiftRecap s) {
    final diffColor =
        s.hasDifference ? AppTheme.danger : AppTheme.success;
    final diffLabel = s.difference >= 0
        ? '+${CurrencyHelper.formatIDR(s.difference)}'
        : '-${CurrencyHelper.formatIDR(s.difference.abs())}';
    String date(DateTime? d) => d == null
        ? '-'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: diffColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.cashierName,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                Text(
                  'Tutup: ${date(s.closedAt)}',
                  style: const TextStyle(
                      fontSize: 11, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                diffLabel,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: diffColor),
              ),
              Text(
                s.hasDifference ? 'Selisih' : 'Pas',
                style: const TextStyle(
                    fontSize: 10.5, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyRow(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12.5, color: AppTheme.textSecondary)),
    );
  }
}

class _KpiData {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  _KpiData(this.label, this.value, this.icon, this.color);
}
