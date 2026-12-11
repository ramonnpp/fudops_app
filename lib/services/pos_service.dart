// ignore_for_file: use_null_aware_elements
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order_item_model.dart';
import '../models/order_model.dart';

class PosService {
  final _supabase = Supabase.instance.client;

  /// Stream realtime: pesanan baru / berubah untuk dipantau di kasir
  Stream<List<OrderModel>> streamOrders({int? tableId}) {
    var query = _supabase.from('orders').stream(primaryKey: ['id']);
    if (tableId != null) {
      query = query.eq('table_id', tableId);
    }
    return query.map(
      (rows) => rows.map((json) => OrderModel.fromMap(json)).toList(),
    );
  }

  Future<OrderModel> createOrder({
    required String invoiceNumber,
    required String orderType, // dine_in | take_away
    required String orderSource, // pos | qr_guest
    required String staffId,
    String? outletId,
    int? shiftId,
    int? tableId,
    int? tableSessionId,
    List<OrderItemModel>? items,
    String? customerName,
  }) async {
    try {
      final subtotal = items?.fold<num>(
            0,
            (sum, item) => sum + item.subtotal,
          ) ??
          0;

      final response = await _supabase
          .from('orders')
          .insert({
            'invoice_number': invoiceNumber,
            'outlet_id': outletId,
            'shift_id': shiftId,
            'table_id': tableId,
            'table_session_id': tableSessionId,
            'staff_id': staffId,
            'customer_name': customerName ?? 'Pelanggan Umum',
            'order_type': orderType,
            'order_source': orderSource,
            'subtotal': subtotal,
            'grand_total': subtotal,
          })
          .select()
          .single();

      final order = OrderModel.fromMap(response);

      // Insert item order
      if (items != null && items.isNotEmpty) {
        final rows = items.map((i) => i.copyWith(orderId: order.id).toMap()).toList();
        await _supabase.from('order_items').insert(rows);
      }

      return order;
    } catch (e) {
      throw Exception('Gagal membuat pesanan: ${e.toString()}');
    }
  }

  /// Ambil tagihan (belum lunas) milik suatu meja / sesi
  Future<List<OrderModel>> getOpenBills({
    int? tableId,
    int? tableSessionId,
  }) async {
    try {
      var query = _supabase
          .from('orders')
          .select()
          .eq('payment_status', 'unpaid');
      if (tableId != null) query = query.eq('table_id', tableId);
      if (tableSessionId != null) {
        query = query.eq('table_session_id', tableSessionId);
      }
      final response = await query.order('created_at');
      return (response as List)
          .map((json) => OrderModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat tagihan meja: ${e.toString()}');
    }
  }

  Future<List<OrderItemModel>> getOrderItems(String orderId) async {
    try {
      final response = await _supabase
          .from('order_items')
          .select()
          .eq('order_id', orderId);
      return (response as List)
          .map((json) => OrderItemModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat item pesanan: ${e.toString()}');
    }
  }

  /// Semua order milik satu shift kasir (untuk rekonsiliasi tutup shift)
  Future<List<OrderModel>> getOrdersByShift(int shiftId) async {
    try {
      final response = await _supabase
          .from('orders')
          .select()
          .eq('shift_id', shiftId)
          .order('created_at');
      return (response as List)
          .map((json) => OrderModel.fromMap(json))
          .toList();
    } catch (e) {
      throw Exception('Gagal memuat pesanan shift: ${e.toString()}');
    }
  }

  Future<void> updatePaymentStatus({
    required String orderId,
    required String status, // paid | void
    String? paymentMethod,
    num? cashReceived,
    num? changeAmount,
    // Breakdown finansial (disimpan saat checkout)
    num? subtotal,
    num? taxAmount,
    num? serviceChargeAmount,
    num? discountAmount,
    num? grandTotal,
  }) async {
    try {
      await _supabase.from('orders').update({
        'payment_status': status,
        'payment_method': paymentMethod,
        'cash_received': cashReceived,
        'change_amount': changeAmount,
        if (subtotal != null) 'subtotal': subtotal,
        if (taxAmount != null) 'tax_amount': taxAmount,
        if (serviceChargeAmount != null) 'service_charge_amount': serviceChargeAmount,
        if (discountAmount != null) 'discount_amount': discountAmount,
        if (grandTotal != null) 'grand_total': grandTotal,
        if (status == 'void') 'order_status': 'cancelled',
      }).eq('id', orderId);
    } catch (e) {
      throw Exception('Gagal memperbarui status pembayaran: ${e.toString()}');
    }
  }
}
