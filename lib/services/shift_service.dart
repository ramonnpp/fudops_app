import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shift_model.dart';

class ShiftService {
  final _supabase = Supabase.instance.client;

  Future<List<ShiftModel>> getOpenShift() async {
    try {
      final response = await _supabase
          .from('cashier_shifts')
          .select()
          .eq('status', 'open')
          .order('opened_at', ascending: false)
          .limit(1);

      return (response as List)
          .map((json) => ShiftModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat shift kasir: ${e.toString()}');
    }
  }

  Future<ShiftModel> createShift({
    required String cashierId,
    required num openingCash,
    String? outletId,
  }) async {
    try {
      final response = await _supabase
          .from('cashier_shifts')
          .insert({
            'cashier_id': cashierId,
            'opening_cash': openingCash,
            'status': 'open',
            'outlet_id': outletId,
          })
          .select()
          .single();

      return ShiftModel.fromMap(response);
    } catch (e) {
      throw Exception('Gagal membuka shift: ${e.toString()}');
    }
  }

  Future<void> closeShift({
    required int shiftId,
    required num actualCash,
    num? expectedCash,
    String? notes,
  }) async {
    try {
      await _supabase.from('cashier_shifts').update({
        'status': 'closed',
        'closed_at': DateTime.now().toIso8601String(),
        'closing_cash_actual': actualCash,
        'expected_cash': expectedCash,
        'difference': expectedCash != null ? actualCash - expectedCash : null,
        'notes': notes,
      }).eq('id', shiftId);
    } catch (e) {
      throw Exception('Gagal menutup shift: ${e.toString()}');
    }
  }

  /// Hitung kas diharapkan di laci saat tutup shift
  /// = modal awal + total penjualan cash (dari tabel orders)
  Future<num> calcExpectedCash(int shiftId) async {
    try {
      final response = await _supabase
          .from('orders')
          .select('grand_total')
          .eq('shift_id', shiftId)
          .eq('payment_method', 'cash')
          .eq('payment_status', 'paid');
      final shift = await _supabase
          .from('cashier_shifts')
          .select('opening_cash')
          .eq('id', shiftId)
          .maybeSingle();
      final opening = (shift?['opening_cash'] as num?) ?? 0;
      final sales = (response as List)
          .fold<num>(0, (sum, o) => sum + ((o['grand_total'] as num?) ?? 0));
      return opening + sales;
    } catch (e) {
      throw Exception('Gagal menghitung kas diharapkan: ${e.toString()}');
    }
  }
}
