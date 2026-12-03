class ShiftModel {
  final String id;
  final String cashierId;
  final DateTime openedAt;
  DateTime? closedAt;
  final num openingCash;
  num? closingCashSystem;
  num? closingCashActual;
  final String status;

  ShiftModel({
    required this.id,
    required this.cashierId,
    required this.openedAt,
    this.closedAt,
    required this.openingCash,
    this.closingCashSystem,
    this.closingCashActual,
    required this.status,
  });

  factory ShiftModel.fromMap(Map<String, dynamic> map) {
    return ShiftModel(
      id: map['id'].toString(),
      cashierId: map['cashier_id'].toString(),
      openedAt: DateTime.parse(map['opened_at'].toString()),
      closedAt: map['closed_at'] != null ? DateTime.parse(map['closed_at'].toString()) : null,
      openingCash: (map['opening_cash'] as num),
      closingCashSystem: map['closing_cash_system'] != null ? (map['closing_cash_system'] as num) : null,
      closingCashActual: map['closing_cash_actual'] != null ? (map['closing_cash_actual'] as num) : null,
      status: map['status'] as String,
    );
  }
}