import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/activity_log_model.dart';
import '../../../models/staff_model.dart';
import '../../../services/audit_service.dart';
import '../../../services/staff_manager_service.dart';

/// Sprint 4 #5 — Audit Log Aktivitas Sensitif (Backoffice).
class AuditLogScreen extends StatefulWidget {
  final StaffModel staff;
  final AuditApi? auditService;
  final StaffManagerApi? staffService;
  const AuditLogScreen({
    super.key,
    required this.staff,
    this.auditService,
    this.staffService,
  });

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  late final AuditApi _audit;
  late final StaffManagerApi _staffSvc;

  List<ActivityLogModel> _logs = [];
  Map<String, String> _staffNames = {};
  bool _loading = true;
  String? _error;
  String? _actionFilter;
  String _search = '';

  bool get _canView =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  @override
  void initState() {
    super.initState();
    _audit = widget.auditService ?? AuditService();
    _staffSvc = widget.staffService ?? StaffManagerService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Nama staf untuk ditampilkan (best-effort)
      try {
        final staffList = await _staffSvc.getStaff();
        _staffNames = {for (final s in staffList) s.id: s.name};
      } catch (_) {}

      final logs = await _audit.getLogs(
        actionType: _actionFilter,
        search: _search,
      );
      if (!mounted) return;
      setState(() {
        _logs = logs;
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

  String _staffName(String? id) {
    if (id == null) return 'Tidak diketahui';
    return _staffNames[id] ?? id.substring(0, id.length.clamp(0, 8));
  }

  String _timeStr(DateTime dt) {
    final local = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Color _actionColor(String action) {
    switch (action) {
      case AuditAction.forceCloseSession:
        return AppTheme.danger;
      case AuditAction.voidOrder:
        return AppTheme.danger;
      case AuditAction.deletePreparedItem:
        return AppTheme.danger;
      case AuditAction.updateMenuPrice:
        return AppTheme.accent;
      case AuditAction.openCashDrawer:
        return const Color(0xFF0284C7);
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _actionIcon(String action) {
    switch (action) {
      case AuditAction.forceCloseSession:
        return Icons.lock_open_rounded;
      case AuditAction.voidOrder:
        return Icons.cancel_rounded;
      case AuditAction.deletePreparedItem:
        return Icons.delete_forever_rounded;
      case AuditAction.updateMenuPrice:
        return Icons.sell_rounded;
      case AuditAction.openCashDrawer:
        return Icons.point_of_sale_rounded;
      default:
        return Icons.history_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canView) {
      return Scaffold(
        appBar: AppBar(title: const Text('Audit Log')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hanya Manajer / Admin yang dapat melihat audit log.',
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
        title: const Text('Audit Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) {
                _search = v;
                _load();
              },
              decoration: const InputDecoration(
                hintText: 'Cari keterangan...',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _filterChip(null, 'Semua'),
                _filterChip(AuditAction.forceCloseSession, 'Tutup Paksa'),
                _filterChip(AuditAction.updateMenuPrice, 'Ubah Harga'),
                _filterChip(AuditAction.voidOrder, 'Void'),
                _filterChip(AuditAction.deletePreparedItem, 'Hapus Item'),
                _filterChip(AuditAction.openCashDrawer, 'Laci Kas'),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildError()
                    : _logs.isEmpty
                        ? _buildEmpty()
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _logs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) => _logTile(_logs[i]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String? id, String label) {
    final active = _actionFilter == id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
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
        onSelected: (_) {
          setState(() => _actionFilter = id);
          _load();
        },
      ),
    );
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

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_rounded,
                size: 48, color: AppTheme.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            const Text('Belum ada aktivitas tercatat',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Aksi sensitif seperti tutup sesi paksa dan ubah harga menu akan muncul di sini.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logTile(ActivityLogModel log) {
    final color = _actionColor(log.actionType);
    final critical = AuditAction.isCritical(log.actionType);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: critical
              ? AppTheme.danger.withValues(alpha: 0.3)
              : AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_actionIcon(log.actionType),
                    color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AuditAction.label(log.actionType),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              Text(
                _timeStr(log.createdAt),
                style: const TextStyle(
                    fontSize: 11, color: AppTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            log.description,
            style: const TextStyle(fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.person_outline_rounded,
                  size: 13, color: AppTheme.textSecondary),
              const SizedBox(width: 4),
              Text(
                'Oleh: ${_staffName(log.staffId)}',
                style: const TextStyle(
                    fontSize: 11.5, color: AppTheme.textSecondary),
              ),
              if (log.authorizedBy != null) ...[
                const SizedBox(width: 10),
                const Icon(Icons.verified_user_outlined,
                    size: 13, color: AppTheme.textSecondary),
                const SizedBox(width: 4),
                Text(
                  'Otorisasi: ${_staffName(log.authorizedBy)}',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppTheme.textSecondary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
