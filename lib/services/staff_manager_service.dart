import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/staff_model.dart';

/// Kontrak CRUD staf — memudahkan pengujian dengan fake.
abstract interface class StaffManagerApi {
  Future<List<StaffModel>> getStaff({bool includeInactive = true});

  /// Apakah [pin] sudah dipakai staf aktif lain (selain [excludingId])?
  Future<bool> isPinTaken(String pin, {String? excludingId});

  Future<void> createStaff(StaffModel staff);
  Future<void> updateStaff(StaffModel staff);
  Future<void> setActive({required String id, required bool active});
}

class StaffManagerService implements StaffManagerApi {
  final SupabaseClient _supabase;

  /// [client] opsional — untuk injeksi fake client pada pengujian.
  StaffManagerService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  @override
  Future<List<StaffModel>> getStaff({bool includeInactive = true}) async {
    try {
      var query = _supabase.from('staff_profiles').select();
      if (!includeInactive) query = query.eq('is_active', true);
      final response = await query.order('name');
      return (response as List)
          .map((json) => StaffModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat daftar staf: ${e.toString()}');
    }
  }

  @override
  Future<bool> isPinTaken(String pin, {String? excludingId}) async {
    try {
      // Cek hanya antar staf AKTIF — spec: tidak boleh ada dua staf aktif
      // dengan PIN yang sama. Staf nonaktif tidak bisa login, jadi diabaikan.
      var query = _supabase
          .from('staff_profiles')
          .select('id')
          .eq('pin_code', pin)
          .eq('is_active', true);
      if (excludingId != null) query = query.neq('id', excludingId);
      final response = await query;
      return (response as List).isNotEmpty;
    } catch (e) {
      throw Exception('Gagal memeriksa PIN: ${e.toString()}');
    }
  }

  @override
  Future<void> createStaff(StaffModel staff) async {
    try {
      await _supabase.from('staff_profiles').insert({
        'name': staff.name,
        'pin_code': staff.pinCode,
        'role': staff.role,
        'is_active': staff.isActive,
      });
    } catch (e) {
      throw Exception('Gagal menambah staf: ${e.toString()}');
    }
  }

  @override
  Future<void> updateStaff(StaffModel staff) async {
    try {
      await _supabase.from('staff_profiles').update({
        'name': staff.name,
        'pin_code': staff.pinCode,
        'role': staff.role,
        'is_active': staff.isActive,
      }).eq('id', staff.id);
    } catch (e) {
      throw Exception('Gagal memperbarui staf: ${e.toString()}');
    }
  }

  @override
  Future<void> setActive({required String id, required bool active}) async {
    try {
      await _supabase
          .from('staff_profiles')
          .update({'is_active': active}).eq('id', id);
    } catch (e) {
      throw Exception('Gagal mengubah status staf: ${e.toString()}');
    }
  }
}
