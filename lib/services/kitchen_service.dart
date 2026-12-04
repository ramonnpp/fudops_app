import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';

class KitchenService {
  final _supabase = Supabase.instance.client;

  Stream<List<OrderModel>> streamOrders({String? outletId}) {
    final base = _supabase
        .from('orders')
        .stream(primaryKey: ['id'])
        .map((rows) => rows.map((j) => OrderModel.fromMap(j)).toList());

    if (outletId == null || outletId.isEmpty) return base;
    return base.map((orders) =>
        orders.where((o) => o.outletId == outletId).toList());
  }

  Stream<List<ProductModel>> streamMenus({String? outletId}) {
    final base = _supabase
        .from('menus')
        .stream(primaryKey: ['id'])
        .map((rows) => rows.map((j) => ProductModel.fromMap(j)).toList());

    if (outletId == null || outletId.isEmpty) return base;
    return base.map(
        (menus) => menus.where((m) => m.outletId == outletId).toList());
  }

  Future<void> updateKitchenStatus({
    required String orderId,
    required String status,
  }) async {
    await _supabase
        .from('orders')
        .update({'kitchen_status': status}).eq('id', orderId);
  }

  Future<void> batchUpdateStatus({
    required List<String> orderIds,
    required String status,
  }) async {
    await _supabase
        .from('orders')
        .update({'kitchen_status': status})
        .inFilter('id', orderIds);
  }

  Future<void> toggleMenuAvailability({
    required int menuId,
    required bool isAvailable,
  }) async {
    await _supabase
        .from('menus')
        .update({'is_available': isAvailable}).eq('id', menuId);
  }

  Future<List<ProductModel>> getAllMenus({String? outletId}) async {
    final PostgrestList result;
    if (outletId != null && outletId.isNotEmpty) {
      result = await _supabase
          .from('menus')
          .select()
          .eq('outlet_id', outletId)
          .order('name');
    } else {
      result = await _supabase.from('menus').select().order('name');
    }
    return result.map((j) => ProductModel.fromMap(j)).toList();
  }

  Future<Map<int, int>> getBatchCookingCount({String? outletId}) async {
    try {
      final PostgrestList orders;
      if (outletId != null && outletId.isNotEmpty) {
        orders = await _supabase
            .from('orders')
            .select('id')
            .inFilter('kitchen_status', ['pending', 'preparing'])
            .eq('outlet_id', outletId);
      } else {
        orders = await _supabase
            .from('orders')
            .select('id')
            .inFilter('kitchen_status', ['pending', 'preparing']);
      }

      if (orders.isEmpty) return {};

      final orderIds =
          orders.map<String>((o) => o['id'].toString()).toList();

      final items = await _supabase
          .from('order_items')
          .select('menu_id, quantity')
          .inFilter('order_id', orderIds);

      final counts = <int, int>{};
      for (final item in items) {
        final mid = item['menu_id'] as int?;
        final qty = item['quantity'] as int? ?? 1;
        if (mid != null) counts[mid] = (counts[mid] ?? 0) + qty;
      }
      return counts;
    } catch (e) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getOrderItems(String orderId) async {
    try {
      final res = await _supabase
          .from('order_items')
          .select()
          .eq('order_id', orderId);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> getTableInfo(int tableId) async {
    try {
      return await _supabase
          .from('restaurant_tables')
          .select()
          .eq('id', tableId)
          .maybeSingle();
    } catch (e) {
      return null;
    }
  }
}
