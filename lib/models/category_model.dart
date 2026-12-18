class CategoryModel {
  final int id;
  final String? outletId;
  final String name;
  final int sortOrder;
  final bool isActive;

  CategoryModel({
    required this.id,
    this.outletId,
    required this.name,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'] as int,
      outletId: map['outlet_id'] as String?,
      name: map['name'] as String,
      sortOrder: map['sort_order'] as int? ?? 0,
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'outlet_id': outletId,
        'name': name,
        'sort_order': sortOrder,
        'is_active': isActive,
      };

  CategoryModel copyWith({
    int? id,
    String? outletId,
    String? name,
    int? sortOrder,
    bool? isActive,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      outletId: outletId ?? this.outletId,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
    );
  }
}
