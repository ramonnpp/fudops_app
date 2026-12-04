import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class ProductService {
  final _supabase = Supabase.instance.client;

  /// Stream realtime perubahan menu (is_available, price, dll.)
  Stream<List<ProductModel>> streamMenus({String? outletId}) {
    final base = _supabase
        .from('menus')
        .stream(primaryKey: ['id'])
        .map((rows) => rows.map((j) => ProductModel.fromMap(j)).toList());
    if (outletId == null || outletId.isEmpty) return base;
    return base.map(
        (menus) => menus.where((m) => m.outletId == outletId).toList());
  }

  Future<List<CategoryModel>> getCategories({String? outletId}) async {
    try {
      var query = _supabase
          .from('categories')
          .select()
          .eq('is_active', true);
      if (outletId != null && outletId.isNotEmpty) {
        query = query.eq('outlet_id', outletId);
      }
      final response = await query.order('sort_order');
      return (response as List)
          .map((json) => CategoryModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat kategori menu: ${e.toString()}');
    }
  }

  Future<List<ProductModel>> getProducts({
    String? outletId,
    int? categoryId,
  }) async {
    try {
      var query = _supabase.from('menus').select().eq('is_available', true);
      if (outletId != null && outletId.isNotEmpty) {
        query = query.eq('outlet_id', outletId);
      }
      if (categoryId != null) {
        query = query.eq('category_id', categoryId);
      }
      final response = await query.order('name');
      return (response as List)
          .map((json) => ProductModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat daftar menu: ${e.toString()}');
    }
  }
}
