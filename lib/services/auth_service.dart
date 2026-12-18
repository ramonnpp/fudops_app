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

  // ==========================================================
  // SINGLE-DEVICE SESSION LOCK
  // ==========================================================

  /// Verifikasi PIN + cek okupansi perangkat.
  /// Kembalikan staff jika PIN cocok dan perangkat bebas.
  ///
  /// Jika PIN benar tapi akun sedang dipakai di perangkat lain,
  /// lempar [StaffSessionLockedException].
  Future<StaffModel> verifyPinWithDeviceCheck({
    required String staffId,
    required String pin,
    required String deviceId,
  }) async {
    try {
      final response = await _supabase
          .from('staff_profiles')
          .select()
          .eq('id', staffId)
          .eq('pin_code', pin)
          .eq('is_active', true)
          .maybeSingle();

      if (response == null) {
        throw Exception('PIN tidak cocok, silakan ulangi.');
      }

      // Cek apakah akun sedang aktif di perangkat lain
      final activeDeviceId = response['active_device_id'] as String?;
      if (activeDeviceId != null && activeDeviceId != deviceId) {
        throw StaffSessionLockedException(
          message:
              'Akun ini sedang aktif digunakan di perangkat lain. '
              'Silakan keluar (Logout) dari perangkat sebelumnya terlebih dahulu.',
        );
      }

      return StaffModel.fromMap(response);
    } on StaffSessionLockedException {
      rethrow;
    } catch (e) {
      if (e is StaffSessionLockedException) rethrow;
      throw Exception('Gagal verifikasi PIN: ${e.toString()}');
    }
  }

  /// Kunci staff ke perangkat ini saat login sukses.
  Future<void> lockDevice({
    required String staffId,
    required String deviceId,
  }) async {
    try {
      await _supabase.from('staff_profiles').update({
        'active_device_id': deviceId,
        'last_active_at': DateTime.now().toIso8601String(),
      }).eq('id', staffId);
    } catch (e) {
      throw Exception('Gagal mengunci perangkat: ${e.toString()}');
    }
  }

  /// Lepas kunci perangkat saat logout / ganti staf (jika masih milik device ini).
  Future<void> unlockDevice({
    required String staffId,
    required String deviceId,
  }) async {
    try {
      // Hanya clear jika kunci masih milik perangkat ini
      await _supabase
          .from('staff_profiles')
          .update({
            'active_device_id': null,
            'last_active_at': null,
          })
          .eq('id', staffId)
          .eq('active_device_id', deviceId);
    } catch (e) {
      throw Exception('Gagal melepas perangkat: ${e.toString()}');
    }
  }

  /// Auto-unlock semua staff yang terkunci oleh deviceId ini.
  /// Dipakai saat: timeout inaktivitas, exit screen tanpa logout.
  Future<void> unlockAllForDevice(String deviceId) async {
    try {
      await _supabase.from('staff_profiles').update({
        'active_device_id': null,
        'last_active_at': null,
      }).eq('active_device_id', deviceId);
    } catch (_) {}
  }
}

/// Error khusus saat akun dikunci di perangkat lain.
class StaffSessionLockedException implements Exception {
  final String message;
  StaffSessionLockedException({required this.message});

  @override
  String toString() => message;
}