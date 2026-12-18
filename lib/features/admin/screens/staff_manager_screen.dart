import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/staff_model.dart';
import '../../../services/staff_manager_service.dart';

/// Sprint 4 #4 — Manajemen Staf (Backoffice).
class StaffManagerScreen extends StatefulWidget {
  final StaffModel staff;
  final StaffManagerApi? service;
  const StaffManagerScreen({super.key, required this.staff, this.service});

  @override
  State<StaffManagerScreen> createState() => _StaffManagerScreenState();
}

class _StaffManagerScreenState extends State<StaffManagerScreen> {
  late final StaffManagerApi _service;

  List<StaffModel> _staffList = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  String _roleFilter = 'all';

  bool get _canEdit =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  static const _roles = ['admin', 'manager', 'cashier', 'kitchen'];

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? StaffManagerService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.getStaff();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _staffList = list;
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

  List<StaffModel> get _filtered {
    final q = _search.trim().toLowerCase();
    return _staffList.where((s) {
      final matchRole = _roleFilter == 'all' || s.role == _roleFilter;
      final matchQ = q.isEmpty || s.name.toLowerCase().contains(q);
      return matchRole && matchQ;
    }).toList();
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manajer';
      case 'cashier':
        return 'Kasir';
      case 'kitchen':
        return 'Dapur';
      default:
        return role;
    }
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return AppTheme.primary;
      case 'manager':
        return const Color(0xFF0284C7);
      case 'cashier':
        return AppTheme.success;
      case 'kitchen':
        return AppTheme.accent;
      default:
        return AppTheme.textSecondary;
    }
  }

  Future<void> _openDialog({StaffModel? existing}) async {
    final draft = await showDialog<_StaffDraft>(
      context: context,
      builder: (_) => _StaffDialog(existing: existing),
    );
    if (draft == null) return;

    // Validasi PIN unik (app-level; DB tidak punya constraint unik)
    try {
      final taken = await _service.isPinTaken(
        draft.pin,
        excludingId: existing?.id,
      );
      if (taken) {
        if (mounted) {
          AppAlert.show(
            context: context,
            type: AppAlertType.warning,
            title: 'PIN sudah dipakai',
            message:
                'PIN ${draft.pin} sudah digunakan staf aktif lain. Pilih PIN berbeda.',
          );
        }
        return;
      }

      if (existing == null) {
        await _service.createStaff(draft.toStaff());
      } else {
        await _service.updateStaff(draft.toStaff(id: existing.id));
      }
      if (!mounted) return;
      AppToast.show(context,
          message:
              existing == null ? 'Staf ditambahkan.' : 'Staf diperbarui.',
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

  Future<void> _toggleActive(StaffModel s) async {
    try {
      await _service.setActive(id: s.id, active: !s.isActive);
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
      appBar: AppBar(title: const Text('Manajemen Staf')),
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
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: const InputDecoration(
              hintText: 'Cari nama staf...',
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
              _roleChip('all', 'Semua'),
              for (final r in _roles) _roleChip(r, _roleLabel(r)),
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
                  itemBuilder: (_, i) => _staffTile(items[i]),
                ),
        ),
        if (_canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openDialog(),
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('Tambah Staf'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _roleChip(String id, String label) {
    final active = _roleFilter == id;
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
        onSelected: (_) => setState(() => _roleFilter = id),
      ),
    );
  }

  Widget _staffTile(StaffModel s) {
    final inactive = !s.isActive;
    final color = _roleColor(s.role);
    return Opacity(
      opacity: inactive ? 0.6 : 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _roleLabel(s.role),
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: color),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        inactive ? 'Nonaktif' : 'Aktif',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: inactive
                              ? AppTheme.textSecondary
                              : AppTheme.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_canEdit)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_rounded, size: 18),
                color: AppTheme.primary,
                onPressed: () => _openDialog(existing: s),
              ),
            Switch(
              value: s.isActive,
              onChanged: _canEdit ? (_) => _toggleActive(s) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.badge_rounded,
                size: 48, color: AppTheme.textSecondary),
            const SizedBox(height: 12),
            const Text('Belum ada staf',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Ketuk tombol + untuk menambah staf pertama.',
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
// STAFF DIALOG
// ============================================================
class _StaffDraft {
  final String name;
  final String pin;
  final String role;
  final bool isActive;
  _StaffDraft(this.name, this.pin, this.role, this.isActive);

  StaffModel toStaff({String? id}) => StaffModel(
        id: id ?? '',
        name: name,
        pinCode: pin,
        role: role,
        isActive: isActive,
      );
}

class _StaffDialog extends StatefulWidget {
  final StaffModel? existing;
  const _StaffDialog({this.existing});

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _pinCtrl;
  late String _role;
  late bool _isActive;

  static const _roles = ['admin', 'manager', 'cashier', 'kitchen'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _pinCtrl = TextEditingController(text: e?.pinCode ?? '');
    _role = e?.role ?? 'cashier';
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manajer';
      case 'cashier':
        return 'Kasir';
      case 'kitchen':
        return 'Dapur';
      default:
        return role;
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _StaffDraft(
        _nameCtrl.text.trim(),
        _pinCtrl.text.trim(),
        _role,
        _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(isEdit ? 'Edit Staf' : 'Tambah Staf'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pinCtrl,
                keyboardType: TextInputType.number,
                keyboardAppearance: Brightness.light,
                obscureText: true,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'PIN 6 Digit',
                  counterText: '',
                ),
                maxLength: 6,
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.length != 6) return 'PIN harus 6 digit angka';
                  if (!RegExp(r'^[0-9]{6}$').hasMatch(t)) {
                    return 'PIN hanya boleh angka';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: _role,
                decoration: const InputDecoration(labelText: 'Jabatan'),
                items: [
                  for (final r in _roles)
                    DropdownMenuItem(
                        value: r, child: Text(_roleLabel(r))),
                ],
                onChanged: (v) => setState(() => _role = v ?? 'cashier'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text('Akun aktif',
                        style: TextStyle(fontSize: 14)),
                  ),
                  Switch(
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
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
