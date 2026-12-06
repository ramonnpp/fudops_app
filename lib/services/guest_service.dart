import 'package:supabase_flutter/supabase_flutter.dart';

/// Service untuk Guest Web — panggil RPC Supabase
class GuestService {
  final _supabase = Supabase.instance.client;

  /// RPC: get_session_menu(p_session_token TEXT)
  /// Validasi sesi & ambil menu + riwayat pesanan
  Future<Map<String, dynamic>> getSessionMenu(String token) async {
    try {
      final response = await _supabase.rpc('get_session_menu', params: {
        'p_session_token': token,
      });
      return Map<String, dynamic>.from(response as Map);
    } catch (e) {
      rethrow;
    }
  }

  /// RPC: submit_guest_order(p_session_token TEXT, p_items JSONB)
  /// Kirim pesanan dari guest ke kitchen
  Future<Map<String, dynamic>> submitGuestOrder({
    required String token,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final response = await _supabase.rpc('submit_guest_order', params: {
        'p_session_token': token,
        'p_items': items,
      });
      return Map<String, dynamic>.from(response as Map);
    } catch (e) {
      rethrow;
    }
  }

  /// Expose client untuk query langsung (bypass stream realtime)
  SupabaseClient get supabase => _supabase;

  /// Stream realtime: perubahan menu (86 sync)
  Stream<List<Map<String, dynamic>>> streamMenus() {
    return _supabase
        .from('menus')
        .stream(primaryKey: ['id'])
        .map((rows) => rows);
  }

  /// Stream realtime: perubahan orders di sesi ini
  Stream<List<Map<String, dynamic>>> streamSessionOrders(String tableSessionId) {
    return _supabase
        .from('orders')
        .stream(primaryKey: ['id'])
        .map((rows) => rows
            .where((o) =>
                o['table_session_id'] == tableSessionId &&
                o['order_source'] == 'qr_guest')
            .toList());
  }

  /// Stream realtime: perubahan sesi meja (untuk expired detection)
  Stream<Map<String, dynamic>?> streamSession(String tableSessionId) {
    return _supabase
        .from('table_sessions')
        .stream(primaryKey: ['id'])
        .map((rows) {
      final s = rows.where((r) => r['id'] == tableSessionId).firstOrNull;
      return s != null ? Map<String, dynamic>.from(s) : null;
    });
  }

  /// Fetch item pesanan untuk satu order
  /// Kalau menu_name kosong di order_items, fetch dari tabel menus
  Future<List<Map<String, dynamic>>> getOrderItems(String orderId) async {
    try {
      final rows = await _supabase
          .from('order_items')
          .select()
          .eq('order_id', orderId)
          .order('created_at');
      final items = List<Map<String, dynamic>>.from(rows);

      // Fallback: menu_name kosong → ambil dari tabel menus
      for (final item in items) {
        final name = item['menu_name']?.toString() ?? '';
        if (name.isEmpty && item['menu_id'] != null) {
          try {
            final menu = await _supabase
                .from('menus')
                .select('name')
                .eq('id', item['menu_id'])
                .maybeSingle();
            if (menu != null) item['menu_name'] = menu['name'];
          } catch (_) {}
        }
      }
      return items;
    } catch (e) {
      return [];
    }
  }
}
