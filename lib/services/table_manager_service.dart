import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/table_model.dart';

/// Kontrak CRUD master meja — memudahkan pengujian dengan fake.
abstract interface class TableManagerApi {
  Future<List<TableModel>> getTables({bool includeInactive = true});
  Future<void> createTable(TableModel table);
  Future<void> updateTable(TableModel table);
  Future<void> setTableActive({required int id, required bool active});
}

class TableManagerService implements TableManagerApi {
  final SupabaseClient _supabase;

  /// [client] opsional — untuk injeksi fake client pada pengujian.
  TableManagerService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  @override
  Future<List<TableModel>> getTables({bool includeInactive = true}) async {
    try {
      var query = _supabase.from('restaurant_tables').select();
      if (!includeInactive) query = query.eq('is_active', true);
      final response = await query.order('table_number');
      return (response as List)
          .map((json) => TableModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat daftar meja: ${e.toString()}');
    }
  }

  @override
  Future<void> createTable(TableModel table) async {
    try {
      await _supabase.from('restaurant_tables').insert({
        'table_number': table.tableNumber,
        'table_name': table.tableName,
        'area': table.area,
        'capacity': table.capacity,
        // Meja baru selalu mulai kosong & aktif
        'status': 'available',
        'is_active': true,
      });
    } catch (e) {
      throw _friendlyError(e, 'menambah');
    }
  }

  @override
  Future<void> updateTable(TableModel table) async {
    try {
      await _supabase.from('restaurant_tables').update({
        'table_number': table.tableNumber,
        'table_name': table.tableName,
        'area': table.area,
        'capacity': table.capacity,
      }).eq('id', table.id);
    } catch (e) {
      throw _friendlyError(e, 'memperbarui');
    }
  }

  @override
  Future<void> setTableActive({required int id, required bool active}) async {
    try {
      await _supabase
          .from('restaurant_tables')
          .update({'is_active': active}).eq('id', id);
    } catch (e) {
      throw Exception('Gagal mengubah status meja: ${e.toString()}');
    }
  }

  /// Terjemahkan error unik table_number menjadi pesan yang ramah.
  Exception _friendlyError(dynamic e, String action) {
    final msg = e.toString();
    if (msg.contains('duplicate key') ||
        msg.contains('restaurant_tables_table_number_key') ||
        msg.contains('unique')) {
      return Exception(
          'Nomor meja sudah dipakai. Gunakan nomor lain.');
    }
    return Exception('Gagal $action meja: $msg');
  }
}
