class ShiftModel {
  final int id;
  final String cashierId;
  final String? outletId;
  final DateTime openedAt;
  DateTime? closedAt;
  final num openingCash;
  num? closingCashSystem;
  num? closingCashActual;
  num? expectedCash;
  num? difference;
  String? notes;
  final String status;

  ShiftModel({
    required this.id,
    required this.cashierId,
    this.outletId,
    required this.openedAt,
    this.closedAt,
    required this.openingCash,
    this.closingCashSystem,
    this.closingCashActual,
    this.expectedCash,
    this.difference,
    this.notes,
    required this.status,
  });

  factory ShiftModel.fromMap(Map<String, dynamic> map) {
    return ShiftModel(
      id: (map['id'] as num).toInt(),
      cashierId: map['cashier_id'].toString(),
      outletId: map['outlet_id'] as String?,
      openedAt: DateTime.parse(map['opened_at'].toString()),
      closedAt: map['closed_at'] != null
          ? DateTime.parse(map['closed_at'].toString())
          : null,
      openingCash: (map['opening_cash'] as num),
      closingCashSystem: (map['closing_cash_system'] as num?)?.toDouble(),
      closingCashActual: (map['closing_cash_actual'] as num?)?.toDouble(),
      expectedCash: (map['expected_cash'] as num?)?.toDouble(),
      difference: (map['difference'] as num?)?.toDouble(),
      notes: map['notes'] as String?,
      status: map['status'] as String,
    );
  }
}
