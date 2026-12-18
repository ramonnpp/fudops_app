import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_alert.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/utils/rupiah_input_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/product_model.dart';
import '../../../models/staff_model.dart';
import '../../../models/activity_log_model.dart';
import '../../../services/audit_service.dart';
import '../../../services/menu_manager_service.dart';

/// Sprint 4 #2 — Manajemen Katalog Menu & Kategori (Backoffice).
class MenuManagerScreen extends StatefulWidget {
  final StaffModel staff;
  final MenuManagerApi? service;
  /// Opsional — untuk injeksi audit palsu pada pengujian.
  final AuditApi? auditService;
  const MenuManagerScreen({
    super.key,
    required this.staff,
    this.service,
    this.auditService,
  });

  @override
  State<MenuManagerScreen> createState() => _MenuManagerScreenState();
}

class _MenuManagerScreenState extends State<MenuManagerScreen>
    with SingleTickerProviderStateMixin {
  late final MenuManagerApi _service;
  late final AuditApi _audit;
  late final TabController _tab;

  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];
  bool _loading = true;
  String? _error;
  String _search = '';

  bool get _canEdit =>
      widget.staff.role == 'admin' || widget.staff.role == 'manager';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? MenuManagerService();
    _audit = widget.auditService ?? AuditService();
    _tab = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cats = await _service.getCategories();
      final prods = await _service.getProducts();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _products = prods;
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

  List<ProductModel> get _filteredProducts {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products
        .where((p) => p.name.toLowerCase().contains(q))
        .toList();
  }

  String _categoryName(int? id) {
    if (id == null) return 'Tanpa Kategori';
    final c = _categories.where((e) => e.id == id).firstOrNull;
    return c?.name ?? 'Tanpa Kategori';
  }

  // ==========================================================
  // CATEGORY ACTIONS
  // ==========================================================
  Future<void> _openCategoryDialog({CategoryModel? existing}) async {
    final result = await showDialog<_CategoryDraft>(
      context: context,
      builder: (_) => _CategoryDialog(existing: existing),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await _service.createCategory(
          name: result.name,
          sortOrder: result.sortOrder,
        );
      } else {
        await _service.updateCategory(
          existing.copyWith(name: result.name, sortOrder: result.sortOrder),
        );
      }
      if (!mounted) return;
      AppToast.show(context,
          message: existing == null ? 'Kategori ditambahkan.' : 'Kategori diperbarui.',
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

  Future<void> _toggleCategory(CategoryModel c) async {
    try {
      await _service.setCategoryActive(id: c.id, active: !c.isActive);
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

  // ==========================================================
  // PRODUCT ACTIONS
  // ==========================================================
  Future<void> _openProductDialog({ProductModel? existing}) async {
    if (_categories.isEmpty) {
      AppAlert.show(
        context: context,
        type: AppAlertType.warning,
        title: 'Belum ada kategori',
        message: 'Tambahkan minimal satu kategori sebelum membuat menu.',
      );
      return;
    }
    final result = await showDialog<_ProductDraft>(
      context: context,
      builder: (_) => _ProductDialog(
        existing: existing,
        categories: _categories,
      ),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await _service.createProduct(result.toProduct());
      } else {
        await _service.updateProduct(result.toProduct(id: existing.id));
        // Catat perubahan harga (aksi sensitif) jika harga berubah.
        if (existing.price != result.price) {
          await _audit.log(
            actionType: AuditAction.updateMenuPrice,
            staffId: widget.staff.id,
            description:
                'Ubah harga "${existing.name}": '
                '${CurrencyHelper.formatIDR(existing.price)} → '
                '${CurrencyHelper.formatIDR(result.price)}.',
            referenceTable: 'menus',
            referenceId: existing.id.toString(),
            metadata: {
              'menu_id': existing.id,
              'old_price': existing.price,
              'new_price': result.price,
            },
          );
        }
      }
      if (!mounted) return;
      AppToast.show(context,
          message: existing == null ? 'Menu ditambahkan.' : 'Menu diperbarui.',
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

  Future<void> _toggleProduct(ProductModel p) async {
    try {
      await _service.setProductAvailable(
          id: p.id, available: !p.isAvailable);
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

  // ==========================================================
  // BUILD
  // ==========================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Manajemen Menu'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Menu'),
            Tab(text: 'Kategori'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : TabBarView(
                  controller: _tab,
                  children: [
                    _buildProductsTab(),
                    _buildCategoriesTab(),
                  ],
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
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // PRODUCTS TAB
  // ----------------------------------------------------------
  Widget _buildProductsTab() {
    final items = _filteredProducts;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: const InputDecoration(
              hintText: 'Cari menu...',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? _emptyState(
                  'Belum ada menu',
                  'Ketuk tombol + untuk menambah menu pertama.')
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _productTile(items[i]),
                ),
        ),
        if (_canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openProductDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah Menu'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _productTile(ProductModel p) {
    final inactive = !p.isAvailable;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: inactive
              ? AppTheme.danger.withValues(alpha: 0.3)
              : AppTheme.border,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 56,
              height: 56,
              child: (p.imageUrl != null && p.imageUrl!.isNotEmpty)
                  ? Image.network(
                      p.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _imagePlaceholder(),
                    )
                  : _imagePlaceholder(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: inactive ? AppTheme.textSecondary : AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _categoryName(p.categoryId),
                  style: const TextStyle(
                      fontSize: 11.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  CurrencyHelper.formatIDR(p.price),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                value: p.isAvailable,
                onChanged: _canEdit ? (_) => _toggleProduct(p) : null,
                thumbColor: WidgetStateProperty.resolveWith((s) =>
                    s.contains(WidgetState.selected)
                        ? AppTheme.success
                        : AppTheme.danger),
              ),
              if (_canEdit)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  color: AppTheme.primary,
                  onPressed: () => _openProductDialog(existing: p),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: AppTheme.background,
      child: const Icon(Icons.restaurant_rounded,
          size: 24, color: AppTheme.textSecondary),
    );
  }

  // ----------------------------------------------------------
  // CATEGORIES TAB
  // ----------------------------------------------------------
  Widget _buildCategoriesTab() {
    return Column(
      children: [
        Expanded(
          child: _categories.isEmpty
              ? _emptyState(
                  'Belum ada kategori',
                  'Ketuk tombol + untuk menambah kategori pertama.')
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _categoryTile(_categories[i]),
                ),
        ),
        if (_canEdit)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openCategoryDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah Kategori'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _categoryTile(CategoryModel c) {
    final inactive = !c.isActive;
    final productCount =
        _products.where((p) => p.categoryId == c.id).length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.category_rounded,
                size: 18, color: AppTheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color:
                        inactive ? AppTheme.textSecondary : AppTheme.textPrimary,
                  ),
                ),
                Text(
                  '$productCount menu • urutan ${c.sortOrder}',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          if (_canEdit)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_rounded, size: 18),
              color: AppTheme.primary,
              onPressed: () => _openCategoryDialog(existing: c),
            ),
          Switch(
            value: c.isActive,
            onChanged: _canEdit ? (_) => _toggleCategory(c) : null,
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.restaurant_menu_rounded,
                size: 48, color: AppTheme.textSecondary),
            const SizedBox(height: 12),
            Text(title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// CATEGORY DIALOG
// ============================================================
class _CategoryDraft {
  final String name;
  final int sortOrder;
  _CategoryDraft(this.name, this.sortOrder);
}

class _CategoryDialog extends StatefulWidget {
  final CategoryModel? existing;
  const _CategoryDialog({this.existing});

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _orderCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _orderCtrl = TextEditingController(
        text: (widget.existing?.sortOrder ?? 0).toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _orderCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _CategoryDraft(
        _nameCtrl.text.trim(),
        int.tryParse(_orderCtrl.text.trim()) ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(isEdit ? 'Edit Kategori' : 'Tambah Kategori'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama Kategori'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Nama wajib diisi'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _orderCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Urutan Tampil',
                helperText: 'Angka kecil tampil lebih dulu',
              ),
            ),
          ],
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

// ============================================================
// PRODUCT DIALOG
// ============================================================
class _ProductDraft {
  final int? categoryId;
  final String name;
  final String? description;
  final num price;
  final String? imageUrl;
  final String kitchenStation;
  final String? sku;
  final bool isAvailable;

  _ProductDraft({
    required this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    required this.kitchenStation,
    this.sku,
    required this.isAvailable,
  });

  ProductModel toProduct({int? id}) => ProductModel(
        id: id ?? 0,
        categoryId: categoryId,
        name: name,
        description: description,
        price: price,
        imageUrl: imageUrl,
        kitchenStation: kitchenStation,
        sku: sku,
        isAvailable: isAvailable,
      );
}

class _ProductDialog extends StatefulWidget {
  final ProductModel? existing;
  final List<CategoryModel> categories;
  const _ProductDialog({this.existing, required this.categories});

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _imageCtrl;
  late final TextEditingController _skuCtrl;

  int? _categoryId;
  String _station = 'kitchen';
  bool _isAvailable = true;

  static const _stations = ['kitchen', 'bar', 'pastry'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _priceCtrl = TextEditingController(
        text: e != null ? formatRupiah(e.price.toInt()) : '');
    _imageCtrl = TextEditingController(text: e?.imageUrl ?? '');
    _skuCtrl = TextEditingController(text: e?.sku ?? '');
    _categoryId = e?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    _station = e?.kitchenStation ?? 'kitchen';
    _isAvailable = e?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _imageCtrl.dispose();
    _skuCtrl.dispose();
    super.dispose();
  }

  String? _emptyToNull(String v) {
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final price = parseRupiahToInt(_priceCtrl.text);
    Navigator.pop(
      context,
      _ProductDraft(
        categoryId: _categoryId,
        name: _nameCtrl.text.trim(),
        description: _emptyToNull(_descCtrl.text),
        price: price,
        imageUrl: _emptyToNull(_imageCtrl.text),
        kitchenStation: _station,
        sku: _emptyToNull(_skuCtrl.text),
        isAvailable: _isAvailable,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(isEdit ? 'Edit Menu' : 'Tambah Menu'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nama Menu'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  // ignore: deprecated_member_use
                  value: _categoryId,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in widget.categories)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  validator: (v) =>
                      v == null ? 'Pilih kategori' : null,
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Harga',
                    prefixText: 'Rp ',
                  ),
                  validator: (v) {
                    final n = parseRupiahToInt(v ?? '');
                    return n <= 0 ? 'Harga harus lebih dari 0' : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Deskripsi (opsional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _imageCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL Gambar (opsional)',
                    hintText: 'https://...',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: _station,
                  decoration: const InputDecoration(labelText: 'Stasiun Dapur'),
                  items: [
                    for (final s in _stations)
                      DropdownMenuItem(
                        value: s,
                        child: Text(s[0].toUpperCase() + s.substring(1)),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _station = v ?? 'kitchen'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _skuCtrl,
                  decoration:
                      const InputDecoration(labelText: 'SKU (opsional)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Tersedia untuk dijual',
                          style: TextStyle(fontSize: 14)),
                    ),
                    Switch(
                      value: _isAvailable,
                      onChanged: (v) => setState(() => _isAvailable = v),
                    ),
                  ],
                ),
              ],
            ),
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
