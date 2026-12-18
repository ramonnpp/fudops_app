import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/activity_log_model.dart';

/// Kontrak audit log — memudahkan pengujian dengan fake.
abstract interface class AuditApi {
  /// Catat aksi sensitif. Gagal mencatat TIDAK boleh menggagalkan aksi utama.
  Future<void> log({
    required String actionType,
    required String description,
    String? staffId,
    String? authorizedBy,
    String? outletId,
    String? referenceTable,
    String? referenceId,
    Map<String, dynamic>? metadata,
  });

  Future<List<ActivityLogModel>> getLogs({
    String? actionType,
    String? search,
    int limit = 100,
  });
}

class AuditService implements AuditApi {
  final SupabaseClient _supabase;

  AuditService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  @override
  Future<void> log({
    required String actionType,
    required String description,
    String? staffId,
    String? authorizedBy,
    String? outletId,
    String? referenceTable,
    String? referenceId,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await _supabase.from('activity_logs').insert({
        'staff_id': staffId,
        'authorized_by': authorizedBy,
        'outlet_id': outletId,
        'action_type': actionType,
        'description': description,
        'reference_table': referenceTable,
        'reference_id': referenceId,
        'metadata': metadata,
      });
    } catch (_) {
      // Best-effort: audit gagal tidak boleh memblokir aksi operasional.
    }
  }

  @override
  Future<List<ActivityLogModel>> getLogs({
    String? actionType,
    String? search,
    int limit = 100,
  }) async {
    try {
      var query = _supabase.from('activity_logs').select();
      if (actionType != null && actionType.isNotEmpty) {
        query = query.eq('action_type', actionType);
      }
      if (search != null && search.trim().isNotEmpty) {
        query = query.ilike('description', '%${search.trim()}%');
      }
      final response =
          await query.order('created_at', ascending: false).limit(limit);
      return (response as List)
          .map((json) => ActivityLogModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat audit log: ${e.toString()}');
    }
  }
}
