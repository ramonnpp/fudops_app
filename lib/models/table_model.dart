class TableModel {
  final int id;
  final String tableNumber;
  final String? tableName;
  final String area;
  final int capacity;
  final String status;
  final bool isActive;
  final String? outletId;

  TableModel({
    required this.id,
    required this.tableNumber,
    this.tableName,
    this.area = 'Indoor',
    this.capacity = 4,
    this.status = 'available',
    this.isActive = true,
    this.outletId,
  });

  bool get isAvailable => status == 'available';
  bool get isOccupied => status == 'occupied';
  bool get isBilling => status == 'billing';

  factory TableModel.fromMap(Map<String, dynamic> map) {
    return TableModel(
      id: map['id'] as int,
      tableNumber: map['table_number'] as String,
      tableName: map['table_name'] as String?,
      area: map['area'] as String? ?? 'Indoor',
      capacity: map['capacity'] as int? ?? 4,
      status: map['status'] as String? ?? 'available',
      isActive: map['is_active'] as bool? ?? true,
      outletId: map['outlet_id'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'table_number': tableNumber,
        'table_name': tableName,
        'area': area,
        'capacity': capacity,
        'status': status,
        'is_active': isActive,
        'outlet_id': outletId,
      };

  TableModel copyWith({
    int? id,
    String? tableNumber,
    String? tableName,
    String? area,
    int? capacity,
    String? status,
    bool? isActive,
    String? outletId,
  }) {
    return TableModel(
      id: id ?? this.id,
      tableNumber: tableNumber ?? this.tableNumber,
      tableName: tableName ?? this.tableName,
      area: area ?? this.area,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      isActive: isActive ?? this.isActive,
      outletId: outletId ?? this.outletId,
    );
  }
}
