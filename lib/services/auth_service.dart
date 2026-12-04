import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/staff_model.dart';

class AuthService {
  final _supabase = Supabase.instance.client;

  Future<void> signInOutlet(String email, String password) async {
    try {
      await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      throw Exception('Gagal aktivasi outlet: ${e.toString()}');
    }
  }

  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      throw Exception('Gagal logout: ${e.toString()}');
    }
  }

  /// Verifikasi PIN supervisor untuk aksi void/hapus (6 digit)
  Future<bool> verifySupervisorPin(String pin) async {
    try {
      final response = await _supabase
          .from('staff_profiles')
          .select()
          .inFilter('role', ['admin', 'manager'])
          .eq('pin_code', pin)
          .eq('is_active', true)
          .maybeSingle();
      return response != null;
    } catch (e) {
      return false;
    }
  }

  Future<StaffModel?> getStaffById(String staffId) async {
    try {
      final response = await _supabase
          .from('staff_profiles')
          .select()
          .eq('id', staffId)
          .maybeSingle();
      if (response == null) return null;
      return StaffModel.fromMap(response);
    } catch (e) {
      return null;
    }
  }

  Future<List<StaffModel>> getActiveStaff() async {
    try {
      final response = await _supabase
          .from('staff_profiles')
          .select()
          .eq('is_active', true)
          .order('name');

      return (response as List)
          .map((json) => StaffModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat daftar staf: ${e.toString()}');
    }
  }
}