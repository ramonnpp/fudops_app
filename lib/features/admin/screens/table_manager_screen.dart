import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/staff_model.dart';
import '../../../models/table_model.dart';
import '../../../services/table_manager_service.dart';

/// Sprint 4 #3 — Manajemen Meja (Backoffice).
class TableManagerScreen extends StatefulWidget {
  final StaffModel staff;
  final TableManagerApi? service;
  const TableManagerScreen({super.key, required this.staff, this.service});

  @override
  State<TableManagerScreen> createState() => _TableManagerScreenState();
}

class _TableManagerScreenState extends State<TableManagerScreen> {
  late final TableManagerApi _service;

  List<TableModel> _tables = [];
  bool _loading = true;
  String? _error;
  String _search = '';

  bool get _canEdit =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? TableManagerService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tables = await _service.getTables();
      if (!mounted) return;
      setState(() {
        _tables = tables;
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

  List<TableModel> get _filtered {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _tables;
    return _tables
        .where((t) =>
            t.tableNumber.toLowerCase().contains(q) ||
            (t.tableName ?? '').toLowerCase().contains(q) ||
            t.area.toLowerCase().contains(q))
        .toList();
  }

  List<String> get _areas {
    final set = <String>{};
    for (final t in _tables) {
      if (t.area.trim().isNotEmpty) set.add(t.area.trim());
    }
    // Pastikan opsi umum selalu ada
    set.addAll(['Indoor', 'Outdoor', 'VIP']);
    return set.toList()..sort();
  }

  Future<void> _openDialog({TableModel? existing}) async {
    final result = await showDialog<_TableDraft>(
      context: context,
      builder: (_) => _TableDialog(existing: existing, areas: _areas),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await _service.createTable(result.toTable());
      } else {
        await _service.updateTable(result.toTable(id: existing.id));
      }
      if (!mounted) return;
      AppToast.show(context,
          message:
              existing == null ? 'Meja ditambahkan.' : 'Meja diperbarui.',
          type: AppToastType.success);
      await _load();
    } catch (e) {
      if (mounted) {
        AppAlert.show(
          context: context,
          type: AppAlertType.error,
          title: 'Gagal menyimpan',
          message: e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _toggleActive(TableModel t) async {
    // Tolak nonaktifkan meja yang sedang terisi.
    if (t.isActive && !t.isAvailable) {
      AppAlert.show(
        context: context,
        type: AppAlertType.warning,
        title: 'Meja sedang terisi',
        message:
            'Meja ${t.tableNumber} sedang dipakai tamu. Tutup sesinya dulu sebelum menonaktifkan.',
      );
      return;
    }
    try {
      await _service.setTableActive(id: t.id, active: !t.isActive);
      await _load();
    } catch (e) {
      if (mounted) {
        AppAlert.show(
          context: context,
          type: AppAlertType.error,
          title: 'Gagal',
          message: e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Manajemen Meja')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _buildBody(),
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

  Widget _buildBody() {
    final items = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari nomor / nama / zona meja...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _summaryChip('Total', '${_tables.length}', AppTheme.primary),
              const SizedBox(width: 8),
              _summaryChip(
                'Aktif',
                '${_tables.where((t) => t.isActive).length}',
                AppTheme.success,
              ),
              const SizedBox(width: 8),
              _summaryChip(
                'Nonaktif',
                '${_tables.where((t) => !t.isActive).length}',
                AppTheme.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: items.isEmpty
              ? _emptyState()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _tableTile(items[i]),
                ),
        ),
        if (_canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah Meja'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _summaryChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _tableTile(TableModel t) {
    final inactive = !t.isActive;
    final occupied = !t.isAvailable;
    return Opacity(
      opacity: inactive ? 0.6 : 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: inactive
                ? AppTheme.border
                : occupied
                    ? AppTheme.danger.withValues(alpha: 0.4)
                    : AppTheme.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: (inactive
                        ? AppTheme.textSecondary
                        : occupied
                            ? AppTheme.danger
                            : AppTheme.success)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                t.tableNumber,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: inactive
                      ? AppTheme.textSecondary
                      : occupied
                          ? AppTheme.danger
                          : AppTheme.success,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.tableName?.isNotEmpty == true
                        ? '${t.tableName} • ${t.tableNumber}'
                        : 'Meja ${t.tableNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${t.area} • ${t.capacity} kursi',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  _statusLabel(t),
                ],
              ),
            ),
            if (_canEdit)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_rounded, size: 18),
                color: AppTheme.primary,
                onPressed: () => _openDialog(existing: t),
              ),
            Switch(
              value: t.isActive,
              onChanged: _canEdit ? (_) => _toggleActive(t) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusLabel(TableModel t) {
    if (!t.isActive) {
      return const Text('Nonaktif',
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary));
    }
    final (label, color) = !t.isAvailable
        ? (t.isBilling ? 'Billing' : 'Terisi', AppTheme.danger)
        : ('Tersedia', AppTheme.success);
    return Text(label,
        style: TextStyle(
            fontSize: 11.5, fontWeight: FontWeight.w700, color: color));
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.table_restaurant_rounded,
                size: 48, color: AppTheme.textSecondary),
            const SizedBox(height: 12),
            const Text('Belum ada meja',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Ketuk tombol + untuk menambah meja pertama.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// TABLE DIALOG
// ============================================================
class _TableDraft {
  final String tableNumber;
  final String? tableName;
  final String area;
  final int capacity;

  _TableDraft({
    required this.tableNumber,
    this.tableName,
    required this.area,
    required this.capacity,
  });

  TableModel toTable({int? id}) => TableModel(
        id: id ?? 0,
        tableNumber: tableNumber,
        tableName: tableName,
        area: area,
        capacity: capacity,
      );
}

class _TableDialog extends StatefulWidget {
  final TableModel? existing;
  final List<String> areas;
  const _TableDialog({this.existing, required this.areas});

  @override
  State<_TableDialog> createState() => _TableDialogState();
}

class _TableDialogState extends State<_TableDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numberCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _capacityCtrl;
  late String _area;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _numberCtrl = TextEditingController(text: e?.tableNumber ?? '');
    _nameCtrl = TextEditingController(text: e?.tableName ?? '');
    _capacityCtrl =
        TextEditingController(text: (e?.capacity ?? 4).toString());
    _area = e?.area ?? (widget.areas.isNotEmpty ? widget.areas.first : 'Indoor');
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _nameCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameCtrl.text.trim();
    Navigator.pop(
      context,
      _TableDraft(
        tableNumber: _numberCtrl.text.trim(),
        tableName: name.isEmpty ? null : name,
        area: _area,
        capacity: int.tryParse(_capacityCtrl.text.trim()) ?? 4,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(isEdit ? 'Edit Meja' : 'Tambah Meja'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _numberCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Nomor Meja',
                  hintText: 'Contoh: T-06 / A1',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nomor meja wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama / Label (opsional)',
                  hintText: 'Contoh: Meja Jendela',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: _area,
                decoration: const InputDecoration(labelText: 'Zona / Area'),
                items: [
                  for (final a in widget.areas)
                    DropdownMenuItem(value: a, child: Text(a)),
                ],
                onChanged: (v) => setState(() => _area = v ?? 'Indoor'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _capacityCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kapasitas Kursi',
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || n < 1) return 'Minimal 1 kursi';
                  if (n > 50) return 'Maksimal 50 kursi';
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(isEdit ? 'Simpan' : 'Tambah'),
        ),
      ],
    );
  }
}
