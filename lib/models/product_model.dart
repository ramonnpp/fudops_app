class ProductModel {
  final int id;
  final String? outletId;
  final int? categoryId;
  final String name;
  final String? description;
  final num price;
  final String? imageUrl;
  final String kitchenStation;
  final String? sku;
  final bool isAvailable;

  ProductModel({
    required this.id,
    this.outletId,
    this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.kitchenStation = 'kitchen',
    this.sku,
    this.isAvailable = true,
  });

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    return ProductModel(
      id: map['id'] as int,
      outletId: map['outlet_id'] as String?,
      categoryId: map['category_id'] as int?,
      name: map['name'] as String,
      description: map['description'] as String?,
      price: (map['price'] as num),
      imageUrl: map['image_url'] as String?,
      kitchenStation: map['kitchen_station'] as String? ?? 'kitchen',
      sku: map['sku'] as String?,
      isAvailable: (map['is_available'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'category_id': categoryId,
        'name': name,
        'description': description,
        'price': price,
        'image_url': imageUrl,
        'kitchen_station': kitchenStation,
        'sku': sku,
        'is_available': isAvailable,
        'outlet_id': outletId,
      };

  ProductModel copyWith({
    int? id,
    String? outletId,
    int? categoryId,
    String? name,
    String? description,
    num? price,
    String? imageUrl,
    String? kitchenStation,
    String? sku,
    bool? isAvailable,
  }) {
    return ProductModel(
      id: id ?? this.id,
      outletId: outletId ?? this.outletId,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      kitchenStation: kitchenStation ?? this.kitchenStation,
      sku: sku ?? this.sku,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }
}
