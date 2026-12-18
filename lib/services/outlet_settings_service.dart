import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/outlet_settings_model.dart';

/// Kontrak akses pengaturan outlet — memudahkan pengujian dengan fake.
abstract interface class OutletSettingsApi {
  Future<OutletSettingsModel> getSettings();
  Future<OutletSettingsModel> getSettingsSafe();
  Future<void> saveSettings(OutletSettingsModel settings);
  Stream<OutletSettingsModel> streamSettings();
}

class OutletSettingsService implements OutletSettingsApi {
  final SupabaseClient _supabase;

  /// [client] opsional — untuk injeksi fake client pada pengujian.
  OutletSettingsService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  /// Baris singleton untuk instalasi single-outlet saat ini.
  /// Saat multi-outlet: ganti dengan id/outlet_id outlet aktif.
  static const String singletonId = 'default';

  /// Ambil konfigurasi outlet. Selalu mengembalikan model (default bila gagal
  /// atau baris belum ada) supaya layar tidak pernah crash karena settings.
  @override
  Future<OutletSettingsModel> getSettings() async {
    try {
      final response = await _supabase
          .from('outlet_settings')
          .select()
          .eq('id', singletonId)
          .maybeSingle();
      if (response == null) return OutletSettingsModel.defaults();
      return OutletSettingsModel.fromMap(response);
    } catch (e) {
      throw Exception('Gagal memuat pengaturan outlet: ${e.toString()}');
    }
  }

  /// Versi toleran: tidak pernah melempar error, dipakai consumer seperti
  /// CheckoutDialog yang cukup butuh nilai pajak/service.
  @override
  Future<OutletSettingsModel> getSettingsSafe() async {
    try {
      return await getSettings();
    } catch (_) {
      return OutletSettingsModel.defaults();
    }
  }

  /// Simpan (upsert) konfigurasi outlet.
  @override
  Future<void> saveSettings(OutletSettingsModel settings) async {
    try {
      await _supabase.from('outlet_settings').upsert({
        'id': singletonId,
        ...settings.toMap(),
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'id');
    } catch (e) {
      throw Exception('Gagal menyimpan pengaturan outlet: ${e.toString()}');
    }
  }

  /// Realtime: perubahan settings dari perangkat lain.
  @override
  Stream<OutletSettingsModel> streamSettings() {
    return _supabase
        .from('outlet_settings')
        .stream(primaryKey: ['id'])
        .eq('id', singletonId)
        .map((rows) => rows.isEmpty
            ? OutletSettingsModel.defaults()
            : OutletSettingsModel.fromMap(rows.first));
  }
}
