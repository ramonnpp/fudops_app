import 'package:fudops_app/features/admin/screens/backoffice_dashboard_screen.dart';
import 'package:fudops_app/models/order_item_model.dart';
import 'package:fudops_app/models/order_model.dart';
import 'package:fudops_app/models/sales_report_model.dart';
import 'package:fudops_app/models/shift_model.dart';
import 'package:fudops_app/models/staff_model.dart';
import 'package:fudops_app/services/reports_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

OrderModel _order({
  required String id,
  required num total,
  String source = 'pos',
  String method = 'cash',
  num discount = 0,
  num tax = 0,
}) =>
    OrderModel(
      id: id,
      invoiceNumber: 'INV-$id',
      orderType: 'dine_in',
      orderSource: source,
      paymentStatus: 'paid',
      paymentMethod: method,
      subtotal: total,
      taxAmount: tax,
      discountAmount: discount,
      grandTotal: total,
      createdAt: DateTime(2026, 12, 18, 10),
    );

OrderItemModel _item(String orderId, String name, int qty, num price) =>
    OrderItemModel(
      orderId: orderId,
      menuName: name,
      quantity: qty,
      unitPrice: price,
    );

ShiftModel _shift(int id, String cashierId,
        {num expected = 100000, num actual = 100000}) =>
    ShiftModel(
      id: id,
      cashierId: cashierId,
      openedAt: DateTime(2026, 12, 18, 8),
      closedAt: DateTime(2026, 12, 18, 16),
      openingCash: 50000,
      expectedCash: expected,
      closingCashActual: actual,
      difference: actual - expected,
      status: 'closed',
    );

class _FakeReports implements ReportsApi {
  _FakeReports(this._report);
  final SalesReport _report;
  bool throwOnLoad = false;
  DateTime? requestedFrom;
  DateTime? requestedTo;

  @override
  Future<SalesReport> getReport({
    required DateTime from,
    required DateTime to,
  }) async {
    if (throwOnLoad) throw Exception('network down');
    requestedFrom = from;
    requestedTo = to;
    return _report;
  }
}

StaffModel _staff(String role) =>
    StaffModel(id: 's1', name: 'Tester', pinCode: '111111', role: role);

void main() {
  group('SalesReport.aggregate', () {
    test('menghitung KPI, kanal, pembayaran, best seller, shift', () {
      final report = SalesReport.aggregate(
        from: DateTime(2026, 12, 18),
        to: DateTime(2026, 12, 18),
        orders: [
          _order(id: 'a', total: 100000, source: 'pos', method: 'cash'),
          _order(id: 'b', total: 50000, source: 'qr_guest', method: 'qris'),
          _order(id: 'c', total: 30000, source: 'pos', method: 'cash'),
        ],
        items: [
          _item('a', 'Nasi Goreng', 2, 32000),
          _item('b', 'Es Kopi', 1, 22000),
          _item('c', 'Nasi Goreng', 1, 32000),
        ],
        shifts: [_shift(1, 's1')],
        staffNames: {'s1': 'Ayu'},
      );

      expect(report.totalOrders, 3);
      expect(report.grossRevenue, 180000);
      expect(report.averageOrderValue, 60000);
      expect(report.qrOrders, 1);
      expect(report.qrRevenue, 50000);
      expect(report.posOrders, 2);
      expect(report.posRevenue, 130000);
      expect(report.paymentBreakdown['cash'], 130000);
      expect(report.paymentBreakdown['qris'], 50000);

      // Best seller: Nasi Goreng 3 porsi > Es Kopi 1 porsi
      expect(report.bestSellers.first.name, 'Nasi Goreng');
      expect(report.bestSellers.first.quantity, 3);

      expect(report.shifts.length, 1);
      expect(report.shifts.first.cashierName, 'Ayu');
      expect(report.shifts.first.hasDifference, false);
    });

    test('selisih kas ditandai', () {
      final report = SalesReport.aggregate(
        from: DateTime(2026, 12, 18),
        to: DateTime(2026, 12, 18),
        orders: const [],
        items: const [],
        shifts: [_shift(1, 's1', expected: 100000, actual: 97000)],
        staffNames: const {},
      );
      expect(report.shifts.first.hasDifference, true);
      expect(report.shifts.first.difference, -3000);
    });

    test('kosong aman', () {
      final report = SalesReport.aggregate(
        from: DateTime(2026, 12, 18),
        to: DateTime(2026, 12, 18),
        orders: const [],
        items: const [],
        shifts: const [],
        staffNames: const {},
      );
      expect(report.totalOrders, 0);
      expect(report.averageOrderValue, 0);
      expect(report.bestSellers, isEmpty);
    });

    test('tren harian mengisi hari kosong dalam rentang', () {
      final report = SalesReport.aggregate(
        from: DateTime(2026, 12, 16),
        to: DateTime(2026, 12, 18),
        orders: [
          // Order tanggal 17 & 18 saja (16 kosong)
          OrderModel(
            id: 'x',
            invoiceNumber: 'INV-x',
            orderType: 'dine_in',
            orderSource: 'pos',
            paymentStatus: 'paid',
            subtotal: 40000,
            grandTotal: 40000,
            createdAt: DateTime(2026, 12, 17, 12),
          ),
          OrderModel(
            id: 'y',
            invoiceNumber: 'INV-y',
            orderType: 'dine_in',
            orderSource: 'pos',
            paymentStatus: 'paid',
            subtotal: 60000,
            grandTotal: 60000,
            createdAt: DateTime(2026, 12, 18, 12),
          ),
        ],
        items: const [],
        shifts: const [],
        staffNames: const {},
      );
      // Rentang 16-18 → 3 titik
      expect(report.dailyTrend.length, 3);
      expect(report.dailyTrend[0].revenue, 0); // 16 kosong
      expect(report.dailyTrend[1].revenue, 40000); // 17
      expect(report.dailyTrend[2].revenue, 60000); // 18
    });

  });

  testWidgets('dashboard menampilkan KPI & daftar', (tester) async {
    final report = SalesReport.aggregate(
      from: DateTime(2026, 12, 18),
      to: DateTime(2026, 12, 18),
      orders: [
        _order(id: 'a', total: 100000, source: 'pos', method: 'cash'),
        _order(id: 'b', total: 50000, source: 'qr_guest', method: 'qris'),
      ],
      items: [
        _item('a', 'Nasi Goreng', 2, 32000),
        _item('b', 'Es Kopi', 1, 22000),
      ],
      shifts: [_shift(1, 's1')],
      staffNames: {'s1': 'Ayu'},
    );
    final fake = _FakeReports(report);

    await tester.pumpWidget(MaterialApp(
      home: BackofficeDashboardScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard & Laporan'), findsOneWidget);
    expect(find.text('Omzet'), findsOneWidget);
    expect(find.text('QR Self-Order'), findsOneWidget);
    expect(fake.requestedFrom, isNotNull);

    // Section menu terlaris & rekap shift ada di bawah — scroll ke sana.
    final listFinder = find.byType(Scrollable).last;
    await tester.drag(listFinder, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Ayu'), findsOneWidget);
  });

  testWidgets('kasir tidak boleh melihat laporan', (tester) async {
    final fake = _FakeReports(SalesReport.empty(
        DateTime(2026, 12, 18), DateTime(2026, 12, 18)));

    await tester.pumpWidget(MaterialApp(
      home: BackofficeDashboardScreen(staff: _staff('cashier'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hanya Manajer / Admin'), findsOneWidget);
  });

  testWidgets('error menampilkan tombol coba lagi', (tester) async {
    final fake = _FakeReports(SalesReport.empty(
        DateTime(2026, 12, 18), DateTime(2026, 12, 18)))
      ..throwOnLoad = true;

    await tester.pumpWidget(MaterialApp(
      home: BackofficeDashboardScreen(staff: _staff('admin'), service: fake),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
