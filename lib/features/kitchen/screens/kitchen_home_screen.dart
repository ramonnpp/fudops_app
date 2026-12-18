import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/order_model.dart';
import '../../../models/staff_model.dart';
import '../../../services/kitchen_service.dart';
import '../../../services/chime_service.dart';
import '../../../services/auth_service.dart';
import '../../auth/screens/staff_pin_screen.dart';
import '../widgets/order_ticket_card.dart';
import '../widgets/stock_toggle_sheet.dart';
import '../widgets/batch_summary_sheet.dart';

class KitchenHomeScreen extends StatefulWidget {
  final StaffModel staff;
  final String? outletId;
  const KitchenHomeScreen({super.key, required this.staff, this.outletId});

  @override
  State<KitchenHomeScreen> createState() => _KitchenHomeScreenState();
}

class _KitchenHomeScreenState extends State<KitchenHomeScreen> {
  final _kitchenService = KitchenService();
  final _authService = AuthService();
  StreamSubscription? _orderSub;

  // Single-device lock + idle timer
  String? _deviceId;
  Timer? _idleTimer;
  static const _idleMinutes = 30;

  List<OrderModel> _allOrders = [];
  final _newReadyOrders = <OrderModel>[];
  bool _bannerVisible = false;
  int _prevPendingCount = 0;

  // Batch cooking summary
  Map<int, int> _batchCounts = {};

  // Lebar di bawah nilai ini dianggap layar HP (kolom jadi tab)
  static const double _narrowBreakpoint = 700;

  @override
  void initState() {
    super.initState();
    _initDeviceAndTimer();
    _subscribeRealtime();
    _loadBatchSummary();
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

  void _resetIdleTimer() => _startIdleTimer();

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

  void _goBack() {
    Navigator.of(context).pushReplacement(
      AppTheme.fadeSlideRoute(const StaffPinScreen()),
    );
  }

  void _subscribeRealtime() {
    _orderSub = _kitchenService.streamOrders(outletId: widget.outletId).listen((
      orders,
    ) {
      if (!mounted) return;
      setState(() => _allOrders = orders);

      final pending = orders
          .where((o) => o.kitchenStatus == 'pending')
          .toList();
      if (pending.length > _prevPendingCount) {
        // Order baru masuk → bunyikan chime
        ChimeService.playOrderChime();
        _prevPendingCount = pending.length;
      } else if (pending.length < _prevPendingCount) {
        _prevPendingCount = pending.length;
      }

      // Cek order jadi ready
      final ready = orders.where((o) => o.kitchenStatus == 'ready').toList();
      if (ready.isNotEmpty && !_bannerVisible) {
        ChimeService.playReadyChime();
        _showReadyBanner(ready);
      }

      _loadBatchSummary();
    }, onError: (_) {});
  }

  void _showReadyBanner(List<OrderModel> readyOrders) {
    setState(() {
      _newReadyOrders.clear();
      _newReadyOrders.addAll(readyOrders.take(5));
      _bannerVisible = true;
    });
    Future.delayed(const Duration(seconds: 12), () {
      if (mounted) setState(() => _bannerVisible = false);
    });
  }

  Future<void> _loadBatchSummary() async {
    final counts = await _kitchenService.getBatchCookingCount(
      outletId: widget.outletId,
    );
    if (mounted) setState(() => _batchCounts = counts);
  }

  List<OrderModel> _byStatus(String status) {
    return _allOrders
        .where(
          (o) =>
              o.kitchenStatus == status &&
              o.kitchenStatus != 'cancelled' &&
              o.paymentStatus != 'void',
        )
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> _showStockSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StockToggleSheet(outletId: widget.outletId),
    );
  }

  Future<void> _showBatchSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BatchSummarySheet(
        batchCounts: _batchCounts,
        outletId: widget.outletId,
      ),
    );
  }

  @override
  void dispose() {
    _orderSub?.cancel();
    _idleTimer?.cancel();
    if (_deviceId != null) _authService.unlockAllForDevice(_deviceId!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _byStatus('pending');
    final preparing = _byStatus('preparing');
    final ready = _byStatus('ready');

    final isNarrow = MediaQuery.sizeOf(context).width < _narrowBreakpoint;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_deviceId != null) await _authService.unlockAllForDevice(_deviceId!);
        _goBack();
      },
      child: Listener(
        onPointerDown: (_) => _resetIdleTimer(),
        child: DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: kdsBg,
            appBar: _buildAppBar(
              pending.length,
              preparing.length,
              ready.length,
              isNarrow,
            ),
            body: Column(
              children: [
                if (_bannerVisible) _buildReadyBanner(),
                Expanded(
                  child: _allOrders.isEmpty
                      ? _buildEmptyState()
                      : isNarrow
                      ? _buildNarrowBody(pending, preparing, ready)
                      : _buildWideBody(pending, preparing, ready),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Layar lebar: tiga kolom berdampingan
  Widget _buildWideBody(
    List<OrderModel> pending,
    List<OrderModel> preparing,
    List<OrderModel> ready,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _buildColumn(
            'Pesanan Baru',
            'pending',
            pending,
            AppTheme.accent,
            Icons.notifications_active_rounded,
          ),
        ),
        _colDivider(),
        Expanded(
          child: _buildColumn(
            'Sedang Dimasak',
            'preparing',
            preparing,
            AppTheme.primary,
            Icons.restaurant_rounded,
          ),
        ),
        _colDivider(),
        Expanded(
          child: _buildColumn(
            'Siap Disaji',
            'ready',
            ready,
            AppTheme.success,
            Icons.check_circle_outline_rounded,
          ),
        ),
      ],
    );
  }

  // Layar HP: tiga kolom menjadi tab yang bisa digeser
  Widget _buildNarrowBody(
    List<OrderModel> pending,
    List<OrderModel> preparing,
    List<OrderModel> ready,
  ) {
    return TabBarView(
      children: [
        _buildColumn(
          'Pesanan Baru',
          'pending',
          pending,
          AppTheme.accent,
          Icons.notifications_active_rounded,
          showHeader: false,
        ),
        _buildColumn(
          'Sedang Dimasak',
          'preparing',
          preparing,
          AppTheme.primary,
          Icons.restaurant_rounded,
          showHeader: false,
        ),
        _buildColumn(
          'Siap Disaji',
          'ready',
          ready,
          AppTheme.success,
          Icons.check_circle_outline_rounded,
          showHeader: false,
        ),
      ],
    );
  }

  PreferredSizeWidget _buildAppBar(
    int pendingCount,
    int preparingCount,
    int readyCount,
    bool isNarrow,
  ) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: kdsSurface,
      foregroundColor: Colors.white,
      titleSpacing: 12,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppTheme.accent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.soup_kitchen_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              isNarrow ? 'Dapur (KDS)' : 'Layar Dapur (KDS)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Badge(
            isLabelVisible: _batchCounts.isNotEmpty,
            label: Text('${_batchCounts.values.fold(0, (a, b) => a + b)}'),
            child: const Icon(Icons.list_alt_rounded, color: Colors.white70),
          ),
          tooltip: 'Ringkasan Masak',
          onPressed: _showBatchSheet,
        ),
        IconButton(
          icon: const Icon(Icons.inventory_2_outlined, color: Colors.white70),
          tooltip: 'Stok Menu',
          onPressed: _showStockSheet,
        ),
        // Nama staff hanya di layar lebar agar tidak sempit
        if (!isNarrow)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person, size: 14, color: AppTheme.accent),
                const SizedBox(width: 5),
                Text(
                  widget.staff.name,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.accent,
                  ),
                ),
              ],
            ),
          ),
        IconButton(
          icon: const Icon(Icons.lock_outline_rounded, color: Colors.white70),
          tooltip: 'Kunci Layar',
          onPressed: _goBack,
        ),
        const SizedBox(width: 4),
      ],
      // Di HP, tab menggantikan header kolom dan menampilkan jumlah tiket
      bottom: isNarrow
          ? TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              indicatorColor: AppTheme.accent,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
              tabs: [
                Tab(text: 'Baru ($pendingCount)'),
                Tab(text: 'Dimasak ($preparingCount)'),
                Tab(text: 'Siap ($readyCount)'),
              ],
            )
          : null,
    );
  }

  Widget _buildReadyBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: AppTheme.success,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${_newReadyOrders.length} pesanan siap disaji!',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _bannerVisible = false),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text(
                'Tutup',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.soup_kitchen_outlined,
              size: 64,
              color: Colors.white.withValues(alpha: 0.15),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada pesanan',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Pesanan baru dari kasir & QR tamu\nakan muncul di sini secara real-time',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.25),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(
    String title,
    String status,
    List<OrderModel> orders,
    Color color,
    IconData icon, {
    bool showHeader = true,
  }) {
    return Column(
      children: [
        if (showHeader)
          // Header kolom
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              border: Border(bottom: BorderSide(color: color, width: 2)),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${orders.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Daftar tiket
        Expanded(
          child: orders.isEmpty
              ? Center(
                  child: Text(
                    '-',
                    style: TextStyle(
                      fontSize: 24,
                      color: color.withValues(alpha: 0.2),
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: orders.length,
                  itemBuilder: (ctx, i) => OrderTicketCard(
                    order: orders[i],
                    status: status,
                    outletId: widget.outletId,
                    onAdvance: () => _advanceStatus(orders[i], status),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _colDivider() => Container(width: 1, color: kdsBorder);

  Future<void> _advanceStatus(OrderModel order, String currentStatus) async {
    String nextStatus;
    switch (currentStatus) {
      case 'pending':
        nextStatus = 'preparing';
      case 'preparing':
        nextStatus = 'ready';
      case 'ready':
        nextStatus = 'served';
      default:
        return;
    }

    try {
      await _kitchenService.updateKitchenStatus(
        orderId: order.id,
        status: nextStatus,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal update: $e')));
      }
    }
  }
}

const Color kdsBg = Color(0xFF0F172A);
const Color kdsSurface = Color(0xFF1E293B);
const Color kdsBorder = Color(0xFF334155);
