import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../services/guest_service.dart';
import '../widgets/guest_order_tracker_sheet.dart';
import 'session_expired_screen.dart';

class GuestMenuScreen extends StatefulWidget {
  final String sessionToken;
  final Map<String, dynamic> sessionData; // dari get_session_menu RPC

  const GuestMenuScreen({
    super.key,
    required this.sessionToken,
    required this.sessionData,
  });

  @override
  State<GuestMenuScreen> createState() => _GuestMenuScreenState();
}

class _GuestMenuScreenState extends State<GuestMenuScreen> {
  final _guestService = GuestService();

  // Session metadata
  String get _tableNumber => widget.sessionData['table_number'] ?? '?';
  String get _outletName => widget.sessionData['outlet_name'] ?? 'FudOps Outlet';

  // Menu & kategori
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  int? _selectedCategoryId;

  // Keranjang guest
  final _cart = <_CartItem>[];
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _loadMenuData();
    _subscribeMenuChanges();
    _subscribeSessionChanges();
  }

  /// Auto-kick: kalau kasir menutup/hanguskan sesi → langsung ke layar expired
  void _subscribeSessionChanges() {
    final sessionId = widget.sessionData['session_id']?.toString() ?? '';
    if (sessionId.isEmpty) return;
    _guestService.streamSession(sessionId).listen((session) {
      if (!mounted) return;
      if (session == null || session['status'] != 'active') {
        // Sesi ditutup / hangus → kick ke layar expired
        Navigator.of(context, rootNavigator: true).pushReplacement(
          AppTheme.fadeSlideRoute(
            const SessionExpiredScreen(
              message: 'Sesi meja Anda telah berakhir.\nSilakan hubungi kasir untuk membuka sesi baru.',
            ),
          ),
        );
      }
    });
  }

  void _loadMenuData() {
    final cats = widget.sessionData['categories'];
    final prods = widget.sessionData['products'];
    if (cats != null) {
      _categories = List<Map<String, dynamic>>.from(cats as List);
    }
    if (prods != null) {
      _products = List<Map<String, dynamic>>.from(prods as List);
    }
    // Default: kategori "Semua" (null), bukan kategori pertama
    _selectedCategoryId = null;
    setState(() {});
  }

  void _subscribeMenuChanges() {
    _guestService.streamMenus().listen((menus) {
      if (!mounted) return;
      setState(() {
        _products = menus.map((m) => Map<String, dynamic>.from(m)).toList();
      });
    });
  }

  // ─── Filtered Products ───
  List<Map<String, dynamic>> get _filteredProducts {
    if (_selectedCategoryId == null) {
      return _products.where((p) => p['is_available'] == true).toList();
    }
    return _products
        .where((p) =>
            p['is_available'] == true &&
            p['category_id'] == _selectedCategoryId)
        .toList();
  }

  // ─── Cart ───
  num get _cartTotal => _cart.fold<num>(0, (sum, item) => sum + item.subtotal);
  int get _cartCount => _cart.fold(0, (sum, item) => sum + item.qty);

  void _addToCart(Map<String, dynamic> product) {
    setState(() {
      final existing = _cart.where((i) => i.productId == product['id']).firstOrNull;
      if (existing != null) {
        existing.qty++;
      } else {
        _cart.add(_CartItem(
          productId: product['id'] as int,
          productName: product['name'] as String,
          price: (product['price'] as num).toDouble(),
          notes: '',
          qty: 1,
        ));
      }
    });
  }

  void _removeFromCart(int index) {
    setState(() {
      if (_cart[index].qty > 1) {
        _cart[index].qty--;
      } else {
        _cart.removeAt(index);
      }
    });
  }

  Future<void> _submitOrder() async {
    if (_cart.isEmpty) return;
    setState(() { _submitting = true; _submitError = null; });

    try {
      final items = _cart.map((i) => {
        'menu_id': i.productId,
        'quantity': i.qty,
        'notes': i.notes,
      }).toList();

      final result = await _guestService.submitGuestOrder(
        token: widget.sessionToken,
        items: items,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() => _cart.clear());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pesanan terkirim! Invoice: ${result['invoice_number']}',
            ),
            backgroundColor: AppTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() => _submitError = result['error'] ?? 'Gagal kirim pesanan');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitError = e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showTracker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GuestOrderTrackerSheet(
        tableSessionId: widget.sessionData['session_id']?.toString() ?? '',
        sessionToken: widget.sessionToken,
      ),
    );
  }

  // ─── Build ───
  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.of(context).size.width < 600;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildCategoryFilter(),
            Expanded(child: _buildProductGrid(isPhone)),
          ],
        ),
      ),
      bottomNavigationBar: _cart.isEmpty ? null : _buildCartBar(),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: AppTheme.primary,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.table_bar, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _outletName,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                Text(
                  'Meja $_tableNumber',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
          // Riwayat pesanan
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.receipt_long_rounded,
                  color: Colors.white, size: 20),
            ),
            onPressed: _showTracker,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilter() {
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          _catChip(null, 'Semua'),
          for (final c in _categories) _catChip(c['id'], c['name']),
        ],
      ),
    );
  }

  Widget _catChip(int? id, String name) {
    final selected = _selectedCategoryId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(name),
        selected: selected,
        onSelected: (_) => setState(() => _selectedCategoryId = id),
        selectedColor: AppTheme.primary,
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppTheme.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: selected ? AppTheme.primary : AppTheme.border),
        showCheckmark: false,
      ),
    );
  }

  Widget _buildProductGrid(bool isPhone) {
    final products = _filteredProducts;
    if (products.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.restaurant_menu, size: 48, color: AppTheme.border),
            SizedBox(height: 12),
            Text('Menu tidak ditemukan',
                style: TextStyle(color: AppTheme.textSecondary)),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isPhone ? 2 : 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.8,
      ),
      itemCount: products.length,
      itemBuilder: (ctx, i) => _buildProductCard(products[i]),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final isAvail = product['is_available'] == true;
    final name = product['name'] ?? '';
    final price = (product['price'] as num?) ?? 0;
    final img = product['image_url'] as String?;
    final desc = product['description'] as String?;

    return InkWell(
      onTap: isAvail ? () => _addToCart(product) : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isAvail ? Colors.white : Colors.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Gambar
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(16)),
                    child: img != null
                        ? Image.network(img, fit: BoxFit.cover, width: double.infinity)
                        : Container(
                            color: AppTheme.background,
                            child: const Icon(Icons.restaurant,
                                size: 36, color: AppTheme.border),
                          ),
                  ),
                  if (!isAvail)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(16)),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.danger,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'HABIS',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isAvail ? AppTheme.textPrimary : AppTheme.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (desc != null && desc.isNotEmpty)
                    Text(
                      desc,
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyHelper.formatIDR(price),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isAvail ? AppTheme.primary : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -2),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cart summary rows
          if (_cart.isNotEmpty) ...[
            for (final item in _cart)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Text('${item.qty}x',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(item.productName,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis)),
                    Text(CurrencyHelper.formatIDR(item.subtotal),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline,
                          size: 18, color: AppTheme.danger),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _removeFromCart(_cart.indexOf(item)),
                    ),
                  ],
                ),
              ),
            const Divider(),
          ],
          // Total & Tombol
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_cartCount item',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary)),
                    Text(CurrencyHelper.formatIDR(_cartTotal),
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: _submitting ? null : _submitOrder,
                  child: _submitting
                      ? const SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Kirim Pesanan',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          if (_submitError != null) ...[
            const SizedBox(height: 8),
            Text(
              _submitError!,
              style: const TextStyle(
                  color: AppTheme.danger, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Cart Item ───
class _CartItem {
  final int productId;
  final String productName;
  final double price;
  final String notes;
  int qty;
  _CartItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.notes,
    required this.qty,
  });
  double get subtotal => price * qty;
}
