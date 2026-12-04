import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/table_model.dart';

class TableService {
  final _supabase = Supabase.instance.client;

  /// Stream realtime untuk posisi meja (denah map)
  Stream<List<TableModel>> streamTables({String? outletId}) {
    if (outletId != null && outletId.isNotEmpty) {
      return _supabase
          .from('restaurant_tables')
          .stream(primaryKey: ['id'])
          .eq('outlet_id', outletId)
          .eq('is_active', true)
          .order('table_number')
          .map((rows) =>
              rows.map((json) => TableModel.fromMap(json)).toList());
    }
    return _supabase
        .from('restaurant_tables')
        .stream(primaryKey: ['id'])
        .eq('is_active', true)
        .order('table_number')
        .map((rows) => rows.map((json) => TableModel.fromMap(json)).toList());
  }

  Future<List<TableModel>> getTables({String? outletId}) async {
    try {
      var query = _supabase
          .from('restaurant_tables')
          .select()
          .eq('is_active', true);
      if (outletId != null && outletId.isNotEmpty) {
        query = query.eq('outlet_id', outletId);
      }
      final response = await query.order('table_number');
      return (response as List)
          .map((json) => TableModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat denah meja: ${e.toString()}');
    }
  }

  /// Update status meja (available / occupied / billing)
  Future<void> updateStatus(int tableId, String status) async {
    try {
      await _supabase
          .from('restaurant_tables')
          .update({'status': status})
          .eq('id', tableId);
    } catch (e) {
      throw Exception('Gagal memperbarui status meja: ${e.toString()}');
    }
  }

  Future<void> setAvailable(int tableId) => updateStatus(tableId, 'available');
  Future<void> setOccupied(int tableId) => updateStatus(tableId, 'occupied');
  Future<void> setBilling(int tableId) => updateStatus(tableId, 'billing');
}
