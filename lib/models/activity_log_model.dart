class ActivityLogModel {
  final String id;
  final String? staffId;
  final String? authorizedBy;
  final String? outletId;
  final String actionType;
  final String description;
  final String? referenceTable;
  final String? referenceId;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;

  ActivityLogModel({
    required this.id,
    this.staffId,
    this.authorizedBy,
    this.outletId,
    required this.actionType,
    required this.description,
    this.referenceTable,
    this.referenceId,
    this.metadata,
    required this.createdAt,
  });

  factory ActivityLogModel.fromMap(Map<String, dynamic> map) {
    return ActivityLogModel(
      id: map['id'].toString(),
      staffId: map['staff_id']?.toString(),
      authorizedBy: map['authorized_by']?.toString(),
      outletId: map['outlet_id']?.toString(),
      actionType: (map['action_type'] as String?) ?? 'unknown',
      description: (map['description'] as String?) ?? '',
      referenceTable: map['reference_table'] as String?,
      referenceId: map['reference_id']?.toString(),
      metadata: map['metadata'] != null
          ? Map<String, dynamic>.from(map['metadata'] as Map)
          : null,
      createdAt:
          DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'staff_id': staffId,
        'authorized_by': authorizedBy,
        'outlet_id': outletId,
        'action_type': actionType,
        'description': description,
        'reference_table': referenceTable,
        'reference_id': referenceId,
        'metadata': metadata,
      };
}

/// Jenis aksi audit yang dicatat (konstanta agar konsisten).
class AuditAction {
  static const forceCloseSession = 'force_close_session';
  static const updateMenuPrice = 'update_menu_price';
  static const voidOrder = 'void_order';
  static const deletePreparedItem = 'delete_prepared_item';
  static const openCashDrawer = 'open_cash_drawer';

  static String label(String action) {
    switch (action) {
      case forceCloseSession:
        return 'Tutup Sesi Paksa';
      case updateMenuPrice:
        return 'Ubah Harga Menu';
      case voidOrder:
        return 'Void Pesanan';
      case deletePreparedItem:
        return 'Hapus Item Dapur';
      case openCashDrawer:
        return 'Buka Laci Kas';
      default:
        return action;
    }
  }

  static bool isCritical(String action) =>
      action == forceCloseSession ||
      action == voidOrder ||
      action == deletePreparedItem;
}
