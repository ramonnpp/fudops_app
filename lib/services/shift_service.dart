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

  Future<ShiftModel> createShift({required String cashierId, required num openingCash}) async {
    try {
      final response = await _supabase
          .from('cashier_shifts')
          .insert({
            'cashier_id': cashierId,
            'opening_cash': openingCash,
            'status': 'open',
          })
          .select()
          .single();

      return ShiftModel.fromMap(response);
    } catch (e) {
      throw Exception('Gagal membuka shift: ${e.toString()}');
    }
  }
}