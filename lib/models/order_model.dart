class OrderModel {
  final String id;
  final String invoiceNumber;
  final String? outletId;
  final int? shiftId;
  final int? tableId;
  final String? tableSessionId;
  final String? staffId;
  final String? tableSessionToken;
  final String customerName;
  final String orderType;
  final String orderStatus;
  final String orderSource;
  final String paymentStatus;
  final String? paymentMethod;
  final num subtotal;
  final num taxAmount;
  final num serviceChargeAmount;
  final num discountAmount;
  final num grandTotal;
  final num? cashReceived;
  final num? changeAmount;
  final String kitchenStatus;
  final DateTime createdAt;

  OrderModel({
    required this.id,
    required this.invoiceNumber,
    this.outletId,
    this.shiftId,
    this.tableId,
    this.tableSessionId,
    this.staffId,
    this.tableSessionToken,
    this.customerName = 'Pelanggan Umum',
    required this.orderType,
    this.orderStatus = 'cooking',
    this.orderSource = 'pos',
    this.paymentStatus = 'unpaid',
    this.paymentMethod,
    this.subtotal = 0,
    this.taxAmount = 0,
    this.serviceChargeAmount = 0,
    this.discountAmount = 0,
    required this.grandTotal,
    this.cashReceived,
    this.changeAmount,
    this.kitchenStatus = 'pending',
    required this.createdAt,
  });

  bool get isPaid => paymentStatus == 'paid';
  bool get isUnpaid => paymentStatus == 'unpaid';
  bool get isFromQr => orderSource == 'qr_guest';
  bool get isDineIn => orderType == 'dine_in';
  bool get isTakeaway => orderType == 'take_away';

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    return OrderModel(
      id: map['id'].toString(),
      invoiceNumber: map['invoice_number'] as String,
      outletId: map['outlet_id'] as String?,
      shiftId: map['shift_id'] as int?,
      tableId: map['table_id'] as int?,
      tableSessionId: map['table_session_id']?.toString() is String
          ? map['table_session_id'].toString()
          : null,
      staffId: map['staff_id'] as String?,
      tableSessionToken: map['table_session_token'] as String?,
      customerName: map['customer_name'] as String? ?? 'Pelanggan Umum',
      orderType: map['order_type'] as String? ?? 'dine_in',
      orderStatus: map['order_status'] as String? ?? 'cooking',
      orderSource: map['order_source'] as String? ?? 'pos',
      paymentStatus: map['payment_status'] as String? ?? 'unpaid',
      paymentMethod: map['payment_method'] as String?,
      subtotal: (map['subtotal'] as num?) ?? 0,
      taxAmount: (map['tax_amount'] as num?) ?? 0,
      serviceChargeAmount: (map['service_charge_amount'] as num?) ?? 0,
      discountAmount: (map['discount_amount'] as num?) ?? 0,
      grandTotal:
          (map['grand_total'] as num?) ?? (map['total_amount'] as num?) ?? 0,
      cashReceived: (map['cash_received'] as num?)?.toDouble(),
      changeAmount: (map['change_amount'] as num?)?.toDouble(),
      kitchenStatus: map['kitchen_status'] as String? ?? 'pending',
      createdAt: DateTime.parse(map['created_at'].toString()),
    );
  }

  Map<String, dynamic> toMap() => {
    'invoice_number': invoiceNumber,
    'outlet_id': outletId,
    'shift_id': shiftId,
    'table_id': tableId,
    'table_session_id': tableSessionId,
    'staff_id': staffId,
    'customer_name': customerName,
    'order_type': orderType,
    'order_status': orderStatus,
    'order_source': orderSource,
    'payment_status': paymentStatus,
    'payment_method': paymentMethod,
    'subtotal': subtotal,
    'tax_amount': taxAmount,
    'service_charge_amount': serviceChargeAmount,
    'discount_amount': discountAmount,
    'grand_total': grandTotal,
    'cash_received': cashReceived,
    'change_amount': changeAmount,
    'kitchen_status': kitchenStatus,
  };

  OrderModel copyWith({
    String? id,
    String? invoiceNumber,
    String? outletId,
    int? shiftId,
    int? tableId,
    String? tableSessionId,
    String? staffId,
    String? tableSessionToken,
    String? customerName,
    String? orderType,
    String? orderStatus,
    String? orderSource,
    String? paymentStatus,
    String? paymentMethod,
    num? subtotal,
    num? taxAmount,
    num? serviceChargeAmount,
    num? discountAmount,
    num? grandTotal,
    num? cashReceived,
    num? changeAmount,
    String? kitchenStatus,
    DateTime? createdAt,
  }) {
    return OrderModel(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      outletId: outletId ?? this.outletId,
      shiftId: shiftId ?? this.shiftId,
      tableId: tableId ?? this.tableId,
      tableSessionId: tableSessionId ?? this.tableSessionId,
      staffId: staffId ?? this.staffId,
      tableSessionToken: tableSessionToken ?? this.tableSessionToken,
      customerName: customerName ?? this.customerName,
      orderType: orderType ?? this.orderType,
      orderStatus: orderStatus ?? this.orderStatus,
      orderSource: orderSource ?? this.orderSource,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      subtotal: subtotal ?? this.subtotal,
      taxAmount: taxAmount ?? this.taxAmount,
      serviceChargeAmount: serviceChargeAmount ?? this.serviceChargeAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      grandTotal: grandTotal ?? this.grandTotal,
      cashReceived: cashReceived ?? this.cashReceived,
      changeAmount: changeAmount ?? this.changeAmount,
      kitchenStatus: kitchenStatus ?? this.kitchenStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
