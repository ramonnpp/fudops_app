class TableSessionModel {
  final String id;
  final String? outletId;
  final int? tableId;
  final String? openedByStaffId;
  final String sessionToken;
  final int guestCount;
  final String status;
  final DateTime openedAt;
  DateTime? closedAt;
  final DateTime expiresAt;

  TableSessionModel({
    required this.id,
    this.outletId,
    this.tableId,
    this.openedByStaffId,
    required this.sessionToken,
    this.guestCount = 1,
    this.status = 'active',
    required this.openedAt,
    this.closedAt,
    required this.expiresAt,
  });

  bool get isActive => status == 'active';
  bool get isExpired =>
      status == 'expired' || (isActive && DateTime.now().isAfter(expiresAt));

  factory TableSessionModel.fromMap(Map<String, dynamic> map) {
    return TableSessionModel(
      id: map['id'].toString(),
      outletId: map['outlet_id'] as String?,
      tableId: map['table_id'] as int?,
      openedByStaffId: map['opened_by_staff_id'] as String?,
      sessionToken: map['session_token'] as String,
      guestCount: map['guest_count'] as int? ?? 1,
      status: map['status'] as String? ?? 'active',
      openedAt: DateTime.parse(map['opened_at'].toString()),
      closedAt: map['closed_at'] != null
          ? DateTime.parse(map['closed_at'].toString())
          : null,
      expiresAt: DateTime.parse(
        map['expires_at']?.toString() ??
            DateTime.now().add(const Duration(minutes: 5)).toIso8601String(),
      ),
    );
  }

  Map<String, dynamic> toMap() => {
        'outlet_id': outletId,
        'table_id': tableId,
        'opened_by_staff_id': openedByStaffId,
        'session_token': sessionToken,
        'guest_count': guestCount,
        'status': status,
        'opened_at': openedAt.toIso8601String(),
        'closed_at': closedAt?.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
      };
}
