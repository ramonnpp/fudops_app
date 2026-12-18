import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order_item_model.dart';
import '../models/order_model.dart';
import '../models/sales_report_model.dart';
import '../models/shift_model.dart';
import '../models/staff_model.dart';

/// Kontrak laporan penjualan — memudahkan pengujian dengan fake.
abstract interface class ReportsApi {
  Future<SalesReport> getReport({required DateTime from, required DateTime to});
}

class ReportsService implements ReportsApi {
  final SupabaseClient _supabase;

  ReportsService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  @override
  Future<SalesReport> getReport({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      // Rentang [from 00:00, to+1hari 00:00)
      final fromIso = DateTime(from.year, from.month, from.day).toUtc();
      final toEnd = DateTime(to.year, to.month, to.day)
          .add(const Duration(days: 1))
          .toUtc();

      // 1. Order lunas dalam rentang
      final orderRows = await _supabase
          .from('orders')
          .select()
          .eq('payment_status', 'paid')
          .gte('created_at', fromIso.toIso8601String())
          .lt('created_at', toEnd.toIso8601String());
      final orders = (orderRows as List)
          .map((j) => OrderModel.fromMap(j))
          .toList();

      // 2. Item dari order-order tsb
      List<OrderItemModel> items = [];
      if (orders.isNotEmpty) {
        final ids = orders.map((o) => o.id).toList();
        final itemRows = await _supabase
            .from('order_items')
            .select()
            .inFilter('order_id', ids);
        items = (itemRows as List)
            .map((j) => OrderItemModel.fromMap(j))
            .toList();
      }

      // 3. Shift yang ditutup dalam rentang
      final shiftRows = await _supabase
          .from('cashier_shifts')
          .select()
          .eq('status', 'closed')
          .gte('closed_at', fromIso.toIso8601String())
          .lt('closed_at', toEnd.toIso8601String());
      final shifts = (shiftRows as List)
          .map((j) => ShiftModel.fromMap(j))
          .toList();

      // 4. Nama staf untuk rekap shift
      Map<String, String> staffNames = {};
      try {
        final staffRows = await _supabase.from('staff_profiles').select();
        staffNames = {
          for (final s in (staffRows as List))
            StaffModel.fromMap(s).id: StaffModel.fromMap(s).name,
        };
      } catch (_) {}

      return SalesReport.aggregate(
        from: from,
        to: to,
        orders: orders,
        items: items,
        shifts: shifts,
        staffNames: staffNames,
      );
    } catch (e) {
      throw Exception('Gagal memuat laporan: ${e.toString()}');
    }
  }
}
