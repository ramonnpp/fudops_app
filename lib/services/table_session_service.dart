import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/table_session_model.dart';

class TableSessionService {
  final _supabase = Supabase.instance.client;

  static String _generateToken() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    return List.generate(8, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  Future<TableSessionModel> openSession({
    required int tableId,
    required String staffId,
    int guestCount = 1,
    int expiryMinutes = 120,
  }) async {
    try {
      final response = await _supabase
          .from('table_sessions')
          .insert({
            'table_id': tableId,
            'opened_by_staff_id': staffId,
            'session_token': _generateToken(),
            'guest_count': guestCount,
            'expires_at': DateTime.now()
                .add(Duration(minutes: expiryMinutes))
                .toIso8601String(),
          })
          .select()
          .single();

      return TableSessionModel.fromMap(response);
    } catch (e) {
      throw Exception('Gagal membuka sesi meja: ${e.toString()}');
    }
  }

  Future<TableSessionModel?> getSessionByToken(String token) async {
    try {
      final response = await _supabase
          .from('table_sessions')
          .select()
          .eq('session_token', token)
          .maybeSingle();
      return response != null ? TableSessionModel.fromMap(response) : null;
    } catch (e) {
      throw Exception('Gagal memuat sesi: ${e.toString()}');
    }
  }

  Future<TableSessionModel?> getActiveSessionForTable(int tableId) async {
    try {
      final response = await _supabase
          .from('table_sessions')
          .select()
          .eq('table_id', tableId)
          .eq('status', 'active')
          .maybeSingle();
      return response != null ? TableSessionModel.fromMap(response) : null;
    } catch (e) {
      throw Exception('Gagal memuat sesi aktif meja: ${e.toString()}');
    }
  }

  Future<void> closeSession(String sessionId) async {
    try {
      // Opsi C: auto-cancel order unpaid di sesi ini
      // (tamu batal / belum jadi pesan) → jangan sampai dimasak dapur
      await _supabase
          .from('orders')
          .update({
            'kitchen_status': 'cancelled',
            'order_status': 'cancelled',
          })
          .eq('table_session_id', sessionId)
          .eq('payment_status', 'unpaid');

      await _supabase
          .from('table_sessions')
          .update({
            'status': 'closed',
            'closed_at': DateTime.now().toIso8601String(),
          })
          .eq('id', sessionId);
    } catch (e) {
      throw Exception('Gagal menutup sesi: ${e.toString()}');
    }
  }

  Future<void> expireSession(String sessionId) async {
    try {
      // Sama: order unpaid → cancelled
      await _supabase
          .from('orders')
          .update({
            'kitchen_status': 'cancelled',
            'order_status': 'cancelled',
          })
          .eq('table_session_id', sessionId)
          .eq('payment_status', 'unpaid');

      await _supabase
          .from('table_sessions')
          .update({
            'status': 'expired',
            'closed_at': DateTime.now().toIso8601String(),
          })
          .eq('id', sessionId);
    } catch (e) {
      throw Exception('Gagal menghanguskan sesi: ${e.toString()}');
    }
  }
}
