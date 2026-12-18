import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

/// Kontrak CRUD master menu & kategori — memudahkan pengujian dengan fake.
abstract interface class MenuManagerApi {
  Future<List<CategoryModel>> getCategories({bool includeInactive = true});
  Future<List<ProductModel>> getProducts({bool includeInactive = true});

  Future<void> createCategory({required String name, int sortOrder = 0});
  Future<void> updateCategory(CategoryModel category);
  Future<void> setCategoryActive({required int id, required bool active});

  Future<void> createProduct(ProductModel product);
  Future<void> updateProduct(ProductModel product);
  Future<void> setProductAvailable({required int id, required bool available});
}

class MenuManagerService implements MenuManagerApi {
  final SupabaseClient _supabase;

  /// [client] opsional — untuk injeksi fake client pada pengujian.
  MenuManagerService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  // ----------------------------------------------------------
  // READ
  // ----------------------------------------------------------
  @override
  Future<List<CategoryModel>> getCategories({bool includeInactive = true}) async {
    try {
      var query = _supabase.from('categories').select();
      if (!includeInactive) query = query.eq('is_active', true);
      final response = await query.order('sort_order');
      return (response as List)
          .map((json) => CategoryModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat kategori: ${e.toString()}');
    }
  }

  @override
  Future<List<ProductModel>> getProducts({bool includeInactive = true}) async {
    try {
      var query = _supabase.from('menus').select();
      if (!includeInactive) query = query.eq('is_available', true);
      final response = await query.order('name');
      return (response as List)
          .map((json) => ProductModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat menu: ${e.toString()}');
    }
  }

  // ----------------------------------------------------------
  // CATEGORIES
  // ----------------------------------------------------------
  @override
  Future<void> createCategory({required String name, int sortOrder = 0}) async {
    try {
      await _supabase.from('categories').insert({
        'name': name,
        'sort_order': sortOrder,
        'is_active': true,
      });
    } catch (e) {
      throw Exception('Gagal menambah kategori: ${e.toString()}');
    }
  }

  @override
  Future<void> updateCategory(CategoryModel category) async {
    try {
      await _supabase.from('categories').update({
        'name': category.name,
        'sort_order': category.sortOrder,
        'is_active': category.isActive,
      }).eq('id', category.id);
    } catch (e) {
      throw Exception('Gagal memperbarui kategori: ${e.toString()}');
    }
  }

  @override
  Future<void> setCategoryActive({
    required int id,
    required bool active,
  }) async {
    try {
      await _supabase
          .from('categories')
          .update({'is_active': active}).eq('id', id);
    } catch (e) {
      throw Exception('Gagal mengubah status kategori: ${e.toString()}');
    }
  }

  // ----------------------------------------------------------
  // PRODUCTS
  // ----------------------------------------------------------
  @override
  Future<void> createProduct(ProductModel product) async {
    try {
      // id & outlet_id sengaja tidak dikirim (id auto, outlet NULL single-outlet)
      final map = Map<String, dynamic>.from(product.toMap())
        ..remove('outlet_id');
      await _supabase.from('menus').insert(map);
    } catch (e) {
      throw Exception('Gagal menambah menu: ${e.toString()}');
    }
  }

  @override
  Future<void> updateProduct(ProductModel product) async {
    try {
      final map = Map<String, dynamic>.from(product.toMap())
        ..remove('outlet_id');
      await _supabase.from('menus').update(map).eq('id', product.id);
    } catch (e) {
      throw Exception('Gagal memperbarui menu: ${e.toString()}');
    }
  }

  @override
  Future<void> setProductAvailable({
    required int id,
    required bool available,
  }) async {
    try {
      await _supabase
          .from('menus')
          .update({'is_available': available}).eq('id', id);
    } catch (e) {
      throw Exception('Gagal mengubah status menu: ${e.toString()}');
    }
  }
}
