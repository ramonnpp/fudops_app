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
}
