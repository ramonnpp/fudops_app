import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/kitchen_service.dart';

class BatchSummarySheet extends StatefulWidget {
  final Map<int, int> batchCounts;
  final String? outletId;
  const BatchSummarySheet({super.key, required this.batchCounts, this.outletId});

  @override
  State<BatchSummarySheet> createState() => _BatchSummarySheetState();
}

class _BatchSummarySheetState extends State<BatchSummarySheet> {
  final _kitchenService = KitchenService();
  Map<int, String> _menuNames = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMenuNames();
  }

  Future<void> _loadMenuNames() async {
    if (widget.batchCounts.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final menus = await _kitchenService.getAllMenus(outletId: widget.outletId);
    final names = <int, String>{};
    for (final m in menus) {
      names[m.id] = m.name;
    }
    if (mounted) setState(() { _menuNames = names; _loading = false; });
  }

  List<MapEntry<int, int>> get _sortedEntries {
    final entries = widget.batchCounts.entries.toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final totalItems = widget.batchCounts.values.fold(0, (a, b) => a + b);

    return Container(
      height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.list_alt_rounded, color: AppTheme.accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Ringkasan Masak',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text('$totalItems porsi total di antrean',
                          style: const TextStyle(fontSize: 12, color: Colors.white38)),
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
                : widget.batchCounts.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline, size: 48, color: AppTheme.success),
                            SizedBox(height: 12),
                            Text('Tidak ada pesanan aktif',
                                style: TextStyle(color: Colors.white54, fontSize: 15, fontWeight: FontWeight.w600)),
                            SizedBox(height: 4),
                            Text('Semua pesanan sudah selesai diproses',
                                style: TextStyle(color: Colors.white30, fontSize: 13)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _sortedEntries.length,
                        itemBuilder: (ctx, i) {
                          final entry = _sortedEntries[i];
                          final name = _menuNames[entry.key] ?? 'Menu #${entry.key}';
                          final qty = entry.value;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36, height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$qty',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.accent),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    name.toUpperCase(),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                                  ),
                                ),
                                Text(
                                  'porsi',
                                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.4)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
