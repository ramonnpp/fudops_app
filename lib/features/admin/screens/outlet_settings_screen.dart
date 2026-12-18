import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/outlet_settings_model.dart';
import '../../../models/staff_model.dart';
import '../../../services/outlet_settings_service.dart';

/// Sprint 4 #1 — Pengaturan Outlet (Backoffice).
///
/// Mengatur profil outlet, aturan pajak & service charge, durasi sesi QR,
/// gambar QRIS statis, serta teks struk & halaman tamu. Hanya bisa dibuka
/// oleh `admin` / `manager`.
class OutletSettingsScreen extends StatefulWidget {
  final StaffModel staff;

  /// Opsional — untuk injeksi service palsu pada pengujian.
  final OutletSettingsApi? service;
  const OutletSettingsScreen({super.key, required this.staff, this.service});

  @override
  State<OutletSettingsScreen> createState() => _OutletSettingsScreenState();
}

class _OutletSettingsScreenState extends State<OutletSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final OutletSettingsApi _service;

  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _serviceCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _welcomeCtrl = TextEditingController();
  final _qrisCtrl = TextEditingController();

  bool _isTaxInclusive = false;
  int _qrDuration = 120;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _durationOptions = [60, 90, 120, 150, 180, 240];

  bool get _canEdit =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? OutletSettingsService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _service.getSettings();
      if (!mounted) return;
      setState(() {
        _nameCtrl.text = s.outletName;
        _addressCtrl.text = s.address ?? '';
        _phoneCtrl.text = s.phone ?? '';
        _taxCtrl.text = _trimNum(s.taxPercentage);
        _serviceCtrl.text = _trimNum(s.serviceChargePercentage);
        _footerCtrl.text = s.receiptFooterText ?? '';
        _welcomeCtrl.text = s.guestWelcomeText ?? '';
        _qrisCtrl.text = s.qrisImageUrl ?? '';
        _isTaxInclusive = s.isTaxInclusive;
        _qrDuration = s.qrSessionDurationMinutes;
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

  String _trimNum(num n) {
    if (n == n.roundToDouble()) return n.toInt().toString();
    return n.toString();
  }

  Future<void> _save() async {
    if (!_canEdit || !_formKey.currentState!.validate()) return;
    // Validasi durasi berada dalam rentang opsi (safety sesuai constraint DB)
    if (_qrDuration < 30 || _qrDuration > 600) {
      AppAlert.show(
        context: context,
        type: AppAlertType.error,
        title: 'Durasi tidak valid',
        message: 'Durasi sesi QR harus antara 30 sampai 600 menit.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final settings = OutletSettingsModel(
        outletName: _nameCtrl.text.trim(),
        address: _emptyToNull(_addressCtrl.text),
        phone: _emptyToNull(_phoneCtrl.text),
        taxPercentage: num.tryParse(_taxCtrl.text.trim()) ?? 0,
        serviceChargePercentage: num.tryParse(_serviceCtrl.text.trim()) ?? 0,
        isTaxInclusive: _isTaxInclusive,
        qrSessionDurationMinutes: _qrDuration,
        qrisImageUrl: _emptyToNull(_qrisCtrl.text.trim()),
        receiptFooterText: _emptyToNull(_footerCtrl.text.trim()),
        guestWelcomeText: _emptyToNull(_welcomeCtrl.text.trim()),
      );
      await _service.saveSettings(settings);
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Pengaturan outlet tersimpan.',
        type: AppToastType.success,
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _emptyToNull(String v) {
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _taxCtrl.dispose();
    _serviceCtrl.dispose();
    _footerCtrl.dispose();
    _welcomeCtrl.dispose();
    _qrisCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Pengaturan Outlet'),
        actions: [
          if (_canEdit && !_loading)
            TextButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded, size: 20),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _buildForm(),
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
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!_canEdit) _buildReadOnlyBanner(),
          _buildSection(
            title: 'Profil Outlet',
            icon: Icons.storefront_rounded,
            children: [
              _field(
                controller: _nameCtrl,
                label: 'Nama Outlet',
                hint: 'Contoh: FudOps Cabang Pusat',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama outlet wajib diisi'
                    : null,
              ),
              _field(
                controller: _addressCtrl,
                label: 'Alamat',
                hint: 'Alamat lengkap untuk struk',
                maxLines: 2,
              ),
              _field(
                controller: _phoneCtrl,
                label: 'Telepon',
                hint: 'Nomor telepon outlet',
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
          _buildSection(
            title: 'Pajak & Service Charge',
            icon: Icons.percent_rounded,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _taxCtrl,
                      label: 'Pajak PB1 (%)',
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9.]')),
                      ],
                      validator: _percentValidator,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      controller: _serviceCtrl,
                      label: 'Service Charge (%)',
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9.]')),
                      ],
                      validator: _percentValidator,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Pajak sudah termasuk harga',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                        SizedBox(height: 2),
                        Text(
                          'Aktif jika harga menu sudah mencakup pajak (tax inclusive).',
                          style: TextStyle(
                              fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _isTaxInclusive,
                    onChanged: _canEdit
                        ? (v) => setState(() => _isTaxInclusive = v)
                        : null,
                  ),
                ],
              ),
            ],
          ),
          _buildSection(
            title: 'Sesi QR Tamu',
            icon: Icons.qr_code_rounded,
            children: [
              DropdownButtonFormField<int>(
                // ignore: deprecated_member_use
                value: _durationOptions.contains(_qrDuration)
                    ? _qrDuration
                    : 120,
                decoration: const InputDecoration(
                  labelText: 'Durasi Sesi QR',
                  helperText: 'Masa berlaku token QR (menit)',
                ),
                items: [
                  for (final m in _durationOptions)
                    DropdownMenuItem(value: m, child: Text('$m menit')),
                ],
                onChanged: _canEdit
                    ? (v) => setState(() => _qrDuration = v ?? 120)
                    : null,
              ),
              _field(
                controller: _qrisCtrl,
                label: 'URL Gambar QRIS Statis',
                hint: 'https://... (gambar QRIS outlet)',
                keyboardType: TextInputType.url,
              ),
            ],
          ),
          _buildSection(
            title: 'Teks Tampilan',
            icon: Icons.text_fields_rounded,
            children: [
              _field(
                controller: _welcomeCtrl,
                label: 'Pesan Selamat Datang (Guest Web)',
                hint: 'Tampil di halaman menu tamu',
                maxLines: 2,
              ),
              _field(
                controller: _footerCtrl,
                label: 'Catatan Kaki Struk',
                hint: 'Tampil di bagian bawah struk',
                maxLines: 2,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_canEdit)
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan Pengaturan'),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildReadOnlyBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.accent.withValues(alpha: 0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: AppTheme.accent, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hanya Manajer / Admin yang dapat mengubah pengaturan ini.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.accent),
            ),
          ),
        ],
      ),
    );
  }

  String? _percentValidator(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final n = num.tryParse(v.trim());
    if (n == null) return 'Angka tidak valid';
    if (n < 0 || n > 100) return 'Harus 0-100';
    return null;
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: _canEdit,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }
}
