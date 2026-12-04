class OrderItemModel {
  final String? id;
  final String orderId;
  final int? menuId;
  final String menuName;
  final String kitchenStation;
  final int quantity;
  final num unitPrice;
  final String? notes;
  final String itemStatus;
  final num subtotal;

  OrderItemModel({
    this.id,
    required this.orderId,
    this.menuId,
    required this.menuName,
    this.kitchenStation = 'kitchen',
    this.quantity = 1,
    required this.unitPrice,
    this.notes,
    this.itemStatus = 'cooking',
    num? subtotal,
  }) : subtotal = subtotal ?? (quantity * unitPrice);

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    return OrderItemModel(
      id: map['id']?.toString(),
      orderId: map['order_id'].toString(),
      menuId: map['menu_id'] as int?,
      menuName: map['menu_name'] as String,
      kitchenStation: map['kitchen_station'] as String? ?? 'kitchen',
      quantity: map['quantity'] as int? ?? 1,
      unitPrice: (map['unit_price'] as num),
      notes: map['notes'] as String?,
      itemStatus: map['item_status'] as String? ?? 'cooking',
      subtotal: (map['subtotal'] as num?) ?? (map['quantity'] as int? ?? 1) * (map['unit_price'] as num),
    );
  }

  Map<String, dynamic> toMap() => {
        'order_id': orderId,
        'menu_id': menuId,
        'menu_name': menuName,
        'kitchen_station': kitchenStation,
        'quantity': quantity,
        'unit_price': unitPrice,
        'notes': notes,
        'item_status': itemStatus,
        'subtotal': subtotal,
      };

  OrderItemModel copyWith({
    String? id,
    String? orderId,
    int? menuId,
    String? menuName,
    String? kitchenStation,
    int? quantity,
    num? unitPrice,
    String? notes,
    String? itemStatus,
    num? subtotal,
  }) {
    return OrderItemModel(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      menuId: menuId ?? this.menuId,
      menuName: menuName ?? this.menuName,
      kitchenStation: kitchenStation ?? this.kitchenStation,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      notes: notes ?? this.notes,
      itemStatus: itemStatus ?? this.itemStatus,
      subtotal: subtotal ?? this.subtotal,
    );
  }
}
