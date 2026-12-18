import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/cart_item_model.dart';
import '../../../models/category_model.dart';
import '../../../models/product_model.dart';
import '../../../models/staff_model.dart';
import '../../../models/shift_model.dart';
import '../../../models/table_model.dart';
import '../../../models/table_session_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/pos_service.dart';
import '../../../services/product_service.dart';
import '../../../services/shift_service.dart';
import '../../../services/table_service.dart';
import '../../../services/table_session_service.dart';
import '../../auth/screens/staff_pin_screen.dart';
import '../../admin/screens/outlet_settings_screen.dart';
import '../widgets/close_shift_dialog.dart';
import '../widgets/open_shift_dialog.dart';
import 'table_map_screen.dart';
import '../widgets/checkout_dialog.dart';

class PosHomeScreen extends StatefulWidget {
  final StaffModel staff;
  const PosHomeScreen({super.key, required this.staff});

  @override
  State<PosHomeScreen> createState() => _PosHomeScreenState();
}

class _PosHomeScreenState extends State<PosHomeScreen> {
  final _shiftService = ShiftService();
  final _productService = ProductService();
  final _posService = PosService();
  final _authService = AuthService();
  final _tableService = TableService();
  final _sessionService = TableSessionService();

  ShiftModel? _activeShift;
  bool _loading = true;

  // Katalog menu
  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];
  int? _selectedCategoryId;
  String _searchQuery = '';

  // Keranjang (order manual saat ini)
  final List<CartItemModel> _cart = [];
  String _orderType = 'take_away';

  // Sesi & tagihan meja aktif
  List<TableModel> _tables = [];
  final Map<int, TableSessionModel> _sessions = {};
  int? _selectedTableId;
  StreamSubscription? _orderSub;
  StreamSubscription? _menuSub;
  StreamSubscription? _tableSub;

  // Single-device lock
  String? _deviceId;
  Timer? _idleTimer;
  static const _idleMinutes = 30;

  @override
  void initState() {
    super.initState();
    _initDeviceAndTimer();
    _loadShift();
  }

  Future<void> _initDeviceAndTimer() async {
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('device_id');
    _startIdleTimer();
  }

  void _startIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(minutes: _idleMinutes), _onIdleTimeout);
  }

  void _resetIdleTimer() {
    if (_activeShift != null) _startIdleTimer();
  }

  Future<void> _onIdleTimeout() async {
    if (_deviceId != null) {
      await _authService.unlockAllForDevice(_deviceId!);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sesi berakhir — tidak ada aktivitas.'),
          backgroundColor: AppTheme.accent,
          duration: Duration(seconds: 2),
        ),
      );
      _goBack();
    }
  }

  // ==========================================================
  // LOAD DATA
  // ==========================================================
  Future<void> _loadShift() async {
    setState(() => _loading = true);
    try {
      final shifts = await _shiftService.getOpenShift();
      if (!mounted) return;

      if (shifts.isEmpty) {
        setState(() => _activeShift = null);
        await _showOpenShiftDialog();
        return;
      }

      final shift = shifts.first;

      if (shift.cashierId != widget.staff.id) {
        final prevStaff = await _authService.getStaffById(shift.cashierId);
        final prevName = prevStaff?.name ?? 'Staff sebelumnya';
        final closeFirst = await _showForceCloseDialog(prevName);
        if (!closeFirst) {
          _goBack();
          return;
        }
        if (!mounted) return;
        final closed = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => CloseShiftDialog(shift: shift),
        );
        if (closed != true) {
          _goBack();
          return;
        }
        final updatedShifts = await _shiftService.getOpenShift();
        if (!mounted) return;
        if (updatedShifts.isEmpty) {
          setState(() => _activeShift = null);
          await _showOpenShiftDialog();
        } else {
          setState(() => _activeShift = updatedShifts.first);
          if (updatedShifts.first.cashierId == widget.staff.id) {
            _loadMenu();
            _loadTables();
            _subscribeOrders();
            _subscribeTables();
          } else {
            _goBack();
          }
        }
        return;
      } else {
        setState(() => _activeShift = shift);
      }

      _loadMenu();
      _loadTables();
      _subscribeOrders();
      _subscribeTables();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memuat shift: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goBack() {
    Navigator.of(context)
        .pushReplacement(AppTheme.fadeSlideRoute(const StaffPinScreen()));
  }

  Future<void> _loadMenu() async {
    try {
      final categories = await _productService.getCategories();
      final products = await _productService.getProducts();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _products = products;
        // Default: kategori "Semua" (null), bukan kategori pertama
        _selectedCategoryId = null;
      });
      _subscribeMenus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memuat menu: $e')));
      }
    }
  }

  Future<void> _loadTables() async {
    try {
      final tables = await _tableService.getTables();
      if (!mounted) return;
      setState(() {
        _tables = tables;
        if (_selectedTableId == null && tables.isNotEmpty) {
          _selectedTableId = tables.first.id;
        }
        // Rebuild sesi dari awal — hapus entry lama dulu
        _sessions.clear();
      });
      for (final t in tables.where((t) => !t.isAvailable)) {
        try {
          final session =
              await _sessionService.getActiveSessionForTable(t.id);
          if (session != null) {
            _sessions[t.id] = session;
          }
        } catch (_) {}
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  // ==========================================================
  // REALTIME: pesanan masuk dari QR tamu
  // ==========================================================
  void _subscribeOrders() {
    _orderSub?.cancel();
    _orderSub = _posService.streamOrders().listen((orders) {
      if (!mounted) return;
      _loadTables();
    }, onError: (_) {});
  }

  void _subscribeTables() {
    _tableSub?.cancel();
    _tableSub = _tableService.streamTables().listen((tables) {
      if (!mounted) return;
      _loadTables();
    }, onError: (_) {});
  }

  void _subscribeMenus() {
    _menuSub?.cancel();
    _menuSub = _productService.streamMenus().listen((menus) {
      if (!mounted) return;
      // Update daftar produk realtime — menu yang di-86 kitchen langsung hilang
      setState(() {
        _products = menus;
      });
    }, onError: (_) {});
  }

  // ==========================================================
  // DIALOG SHIFT
  // ==========================================================
  Future<bool> _showForceCloseDialog(String prevStaffName) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: AppTheme.accent, size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Shift Belum Ditutup',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Shift milik **$prevStaffName** masih terbuka.\nTutup shift tersebut terlebih dahulu sebelum mulai shift baru.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.danger,
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Tutup Shift Tersebut'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }
  Future<void> _showOpenShiftDialog() async {
    if (!mounted) return;
    final result = await showDialog<ShiftModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OpenShiftDialog(staff: widget.staff),
    );
    if (result != null && mounted) {
      setState(() => _activeShift = result);
      _loadMenu();
      _loadTables();
      _subscribeOrders();
      _subscribeTables();
    } else if (mounted) {
      _goBack();
    }
  }

  // ==========================================================
  // KERANJANG
  // ==========================================================
  List<ProductModel> get _filteredProducts {
    final q = _searchQuery.toLowerCase();
    return _products.where((p) {
      final inCategory = _selectedCategoryId == null || p.categoryId == _selectedCategoryId;
      final inSearch = q.isEmpty || p.name.toLowerCase().contains(q);
      return inCategory && inSearch && p.isAvailable;
    }).toList();
  }

  num get _cartTotal => _cart.fold<num>(0, (sum, i) => sum + i.subtotal);

  void _addToCart(ProductModel product) {
    setState(() {
      final existing = _cart.where((i) => i.product.id == product.id).firstOrNull;
      if (existing != null) {
        existing.quantity++;
      } else {
        _cart.add(CartItemModel(product: product));
      }
    });
  }

  void _incrementItem(int index) => setState(() => _cart[index].quantity++);
  void _decrementItem(int index) {
    setState(() {
      if (_cart[index].quantity > 1) {
        _cart[index].quantity--;
      } else {
        _cart.removeAt(index);
      }
    });
  }



  // ==========================================================
  // BUILD
  // ==========================================================
  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width >= 768;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_deviceId != null) await _authService.unlockAllForDevice(_deviceId!);
        _goBack();
      },
      child: Listener(
        onPointerDown: (_) => _resetIdleTimer(),
        child: Scaffold(
          backgroundColor: AppTheme.background,
          appBar: _buildAppBar(),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : isTablet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 240,
                          child: _buildLeftPanel(),
                        ),
                        Expanded(
                          child: _buildMenuCatalog(),
                        ),
                        SizedBox(
                          width: 300,
                          child: _buildCartPanel(),
                        ),
                      ],
                    )
              : _buildPhoneLayout(),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.point_of_sale_rounded, size: 20, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Text(
            'Kasir FudOps • ${widget.staff.name}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      actions: [
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.grid_view_rounded),
          tooltip: 'Denah Meja',
          onPressed: () => Navigator.of(context).push(
            AppTheme.fadeSlideRoute(TableMapScreen(staff: widget.staff)),
          ),
        ),
        if (widget.staff.role == 'admin' || widget.staff.role == 'manager')
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'Pengaturan Outlet',
            onPressed: () => Navigator.of(context).push(
              AppTheme.fadeSlideRoute(
                OutletSettingsScreen(staff: widget.staff),
              ),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.lock_outline_rounded),
          tooltip: 'Tutup Shift',
          onPressed: () => _openCloseShiftDialog(),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  // ==========================================================
  // LEFT PANEL — meja & tagihan aktif
  // ==========================================================
  Widget _buildLeftPanel() {
    final occupied = _tables.where((t) => !t.isAvailable).toList();
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tagihan Aktif', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                Text('${occupied.length} meja terisi', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: occupied.isEmpty
                ? const Center(child: Text('Tidak ada meja aktif', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: occupied.length,
                    itemBuilder: (ctx, i) {
                      final t = occupied[i];
                      final session = _sessions[t.id];
                      final color = t.isBilling ? AppTheme.danger : AppTheme.primary;
                      return InkWell(
                        onTap: () => _openTableBill(t),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: t.isBilling ? AppTheme.danger.withValues(alpha: 0.06) : null,
                            border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(t.tableNumber, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(session != null ? '${session.guestCount} tamu' : '', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                    Text(t.isBilling ? 'Billing' : 'Terisi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openTableBill(TableModel t) async {
    final bills = await _posService.getOpenBills(tableId: t.id);
    if (!mounted || bills.isEmpty) return;
    await showDialog(
      context: context,
      builder: (_) => CheckoutDialog(table: t, bills: bills, staff: widget.staff),
    );
    _loadTables();
  }

  // ==========================================================
  // MENU KATALOG — grid 4 kolom tablet / 2 kolom hp
  // ==========================================================
  Widget _buildMenuCatalog() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Cari menu...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        // Kategori tabs
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              _categoryChip(null, 'Semua'),
              for (final c in _categories) _categoryChip(c.id, c.name),
            ],
          ),
        ),
        // Grid produk
        Expanded(
          child: _filteredProducts.isEmpty
              ? const Center(child: Text('Menu tidak ditemukan', style: TextStyle(color: AppTheme.textSecondary)))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: _filteredProducts.length,
                  itemBuilder: (ctx, i) => _buildProductCard(_filteredProducts[i]),
                ),
        ),
      ],
    );
  }

  Widget _categoryChip(int? id, String name) {
    final selected = _selectedCategoryId == id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(name),
        selected: selected,
        onSelected: (_) => setState(() => _selectedCategoryId = id),
        selectedColor: AppTheme.primary,
        backgroundColor: AppTheme.background,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: selected ? AppTheme.primary : AppTheme.border),
        showCheckmark: false,
      ),
    );
  }

  Widget _buildProductCard(ProductModel p) {
    return InkWell(
      onTap: () => _addToCart(p),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: p.imageUrl != null
                    ? Image.network(p.imageUrl!, fit: BoxFit.cover)
                    : Container(color: AppTheme.background, child: const Icon(Icons.restaurant_rounded, size: 36, color: AppTheme.textSecondary)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(CurrencyHelper.formatIDR(p.price), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.primary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // CART PANEL — keranjang manual
  // ==========================================================
  Widget _buildCartPanel() {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Keranjang Manual', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                if (_cart.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _cart.clear()),
                    child: const Text('Hapus', style: TextStyle(fontSize: 12, color: AppTheme.danger)),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _cart.isEmpty
                ? const Center(child: Text('Ketuk menu untuk\nmenambah ke keranjang', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: _cart.length,
                    itemBuilder: (ctx, i) {
                      final item = _cart[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5))),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.product.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  Text(CurrencyHelper.formatIDR(item.unitPrice), style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                              onPressed: () => _decrementItem(i),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              color: AppTheme.textSecondary,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_rounded, size: 20),
                              onPressed: () => _incrementItem(i),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              color: AppTheme.primary,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          // Order type selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: DropdownButtonFormField<String>(
              // ignore: deprecated_member_use
              value: _orderType,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Tipe Pesanan',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: const [
                DropdownMenuItem(value: 'take_away', child: Text('Takeaway')),
                DropdownMenuItem(value: 'delivery', child: Text('Delivery')),
              ],
              onChanged: (v) => setState(() => _orderType = v ?? 'dine_in'),
            ),
          ),
          // Total & Bayar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text(CurrencyHelper.formatIDR(_cartTotal), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    minimumSize: const Size(0, 50),
                  ),
                  onPressed: _cart.isEmpty ? null : _submitCartOrder,
                  child: const Text('Simpan & Bayar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitCartOrder() async {
    if (_cart.isEmpty) return;

    // DEFERRED SAVE: cart items tidak disimpan ke DB sebelum pembayaran dikonfirmasi.
    // Jika checkout dibatalkan, keranjang tetap utuh.
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => CheckoutDialog(
        staff: widget.staff,
        // bills kosong = manual order; cart items passed untuk diproses setelah bayar
        cartItems: List.from(_cart),
        orderType: _orderType,
        shiftId: _activeShift?.id,
        onPaymentSuccess: () {
          // Baru kosongkan keranjang setelah pembayaran berhasil
          setState(() => _cart.clear());
        },
      ),
    );
  }

  // ==========================================================
  // PHONE LAYOUT — HP portrait stack
  // ==========================================================
  Widget _buildPhoneLayout() {
    return Column(
      children: [
        Expanded(child: _buildMenuCatalog()),
        if (_cart.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${_cart.fold<int>(0, (s, i) => s + i.quantity)} item', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                      Text(CurrencyHelper.formatIDR(_cartTotal), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.primary)),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  onPressed: _submitCartOrder,
                  child: const Text('Pesan Sekarang'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openCloseShiftDialog() async {
    if (_activeShift == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada shift aktif. Buka shift baru terlebih dahulu.'),
          backgroundColor: AppTheme.accent,
        ),
      );
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CloseShiftDialog(shift: _activeShift!),
    );
    if (result == true && mounted) {
      // Lepas kunci: auto-unlock semua staff yang terkunci device ini
      if (_deviceId != null) {
        await _authService.unlockAllForDevice(_deviceId!);
      }
      _goBack();
    }
  }

  @override
  void dispose() {
    _orderSub?.cancel();
    _menuSub?.cancel();
    _tableSub?.cancel();
    _idleTimer?.cancel();
    // Auto-unlock saat exit tanpa tutup shift
    if (_deviceId != null) {
      _authService.unlockAllForDevice(_deviceId!);
    }
    super.dispose();
  }
}
