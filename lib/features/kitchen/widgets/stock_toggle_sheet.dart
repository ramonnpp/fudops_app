import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/product_model.dart';
import '../../../services/kitchen_service.dart';

class StockToggleSheet extends StatefulWidget {
  final String? outletId;
  const StockToggleSheet({super.key, this.outletId});

  @override
  State<StockToggleSheet> createState() => _StockToggleSheetState();
}

class _StockToggleSheetState extends State<StockToggleSheet> {
  final _kitchenService = KitchenService();
  List<ProductModel> _menus = [];
  StreamSubscription? _menuSub;
  String _search = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMenus();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    _menuSub = _kitchenService.streamMenus(outletId: widget.outletId).listen(
      (menus) {
        if (mounted) setState(() => _menus = menus);
      },
    );
  }

  Future<void> _loadMenus() async {
    setState(() => _loading = true);
    final menus = await _kitchenService.getAllMenus(outletId: widget.outletId);
    if (mounted) setState(() { _menus = menus; _loading = false; });
  }

  Future<void> _toggle(ProductModel menu) async {
    await _kitchenService.toggleMenuAvailability(
      menuId: menu.id,
      isAvailable: !menu.isAvailable,
    );
    setState(() {
      final idx = _menus.indexWhere((m) => m.id == menu.id);
      if (idx >= 0) {
        _menus[idx] = menu.copyWith(isAvailable: !menu.isAvailable);
      }
    });
  }

  List<ProductModel> get _filtered {
    final q = _search.toLowerCase();
    return _menus
        .where((m) => q.isEmpty || m.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  void dispose() {
    _menuSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soldOut = _filtered.where((m) => !m.isAvailable).toList();
    final available = _filtered.where((m) => m.isAvailable).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.inventory_2_outlined,
                      color: AppTheme.danger, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Stok Menu (86)',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text('Toggle habis/tersedia — sync langsung ke QR & POS',
                          style: TextStyle(fontSize: 12, color: Colors.white38)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white38),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Cari menu...',
                hintStyle: const TextStyle(color: Colors.white30),
                prefixIcon: const Icon(Icons.search, color: Colors.white30),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
                : _filtered.isEmpty
                    ? const Center(
                        child: Text('Menu tidak ditemukan',
                            style: TextStyle(color: Colors.white38, fontSize: 14)))
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          if (soldOut.isNotEmpty) ...[
                            _sectionHeader('HABIS (${soldOut.length})', AppTheme.danger),
                            for (final m in soldOut) _menuTile(m),
                            const SizedBox(height: 16),
                          ],
                          if (available.isNotEmpty) ...[
                            _sectionHeader('TERSEDIA (${available.length})', AppTheme.success),
                            for (final m in available) _menuTile(m),
                          ],
                          const SizedBox(height: 24),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Container(width: 3, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _menuTile(ProductModel menu) {
    final isSoldOut = !menu.isAvailable;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isSoldOut ? AppTheme.danger.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSoldOut ? AppTheme.danger.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          if (menu.imageUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(menu.imageUrl!, width: 44, height: 44, fit: BoxFit.cover),
            )
          else
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.restaurant, color: Colors.white24, size: 22),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(menu.name,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                        color: isSoldOut ? Colors.white38 : Colors.white)),
                if (menu.description != null && menu.description!.isNotEmpty)
                  Text(menu.description!,
                      style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.4)),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Switch(
            value: menu.isAvailable,
            onChanged: (_) => _toggle(menu),
            thumbColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return AppTheme.success;
              return AppTheme.danger;
            }),
            trackColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return AppTheme.success.withValues(alpha: 0.4);
              }
              return AppTheme.danger.withValues(alpha: 0.2);
            }),
          ),
        ],
      ),
    );
  }
}
