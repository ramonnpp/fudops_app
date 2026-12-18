import 'order_model.dart';
import 'order_item_model.dart';
import 'shift_model.dart';

class BestSeller {
  final String name;
  final int quantity;
  final num revenue;
  BestSeller({required this.name, required this.quantity, required this.revenue});
}

/// Satu titik tren harian: total omzet & jumlah transaksi pada tanggal itu.
class DailyPoint {
  final DateTime date; // date-only
  final num revenue;
  final int orders;
  DailyPoint({required this.date, required this.revenue, required this.orders});
}

class ShiftRecap {
  final String shiftId;
  final String cashierName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final num openingCash;
  final num expectedCash;
  final num actualCash;
  final num difference;
  ShiftRecap({
    required this.shiftId,
    required this.cashierName,
    required this.openedAt,
    this.closedAt,
    required this.openingCash,
    required this.expectedCash,
    required this.actualCash,
    required this.difference,
  });

  bool get hasDifference => difference.abs() > 0.5;
}

class SalesReport {
  final DateTime from;
  final DateTime to;
  final int totalOrders;
  final num grossRevenue;
  final num totalDiscount;
  final num totalTax;
  final num totalService;
  final num averageOrderValue;

  final int qrOrders;
  final num qrRevenue;
  final int posOrders;
  final num posRevenue;

  /// key: cash / qris / debit (+ lainnya)
  final Map<String, num> paymentBreakdown;
  final List<BestSeller> bestSellers;
  final List<ShiftRecap> shifts;
  final List<DailyPoint> dailyTrend;

  SalesReport({
    required this.from,
    required this.to,
    required this.totalOrders,
    required this.grossRevenue,
    required this.totalDiscount,
    required this.totalTax,
    required this.totalService,
    required this.averageOrderValue,
    required this.qrOrders,
    required this.qrRevenue,
    required this.posOrders,
    required this.posRevenue,
    required this.paymentBreakdown,
    required this.bestSellers,
    required this.shifts,
    this.dailyTrend = const [],
  });

  static SalesReport empty(DateTime from, DateTime to) => SalesReport(
        from: from,
        to: to,
        totalOrders: 0,
        grossRevenue: 0,
        totalDiscount: 0,
        totalTax: 0,
        totalService: 0,
        averageOrderValue: 0,
        qrOrders: 0,
        qrRevenue: 0,
        posOrders: 0,
        posRevenue: 0,
        paymentBreakdown: const {},
        bestSellers: const [],
        shifts: const [],
      );

  /// Agregasi murni dari data mentah — tanpa akses jaringan,
  /// sehingga mudah diuji.
  static SalesReport aggregate({
    required DateTime from,
    required DateTime to,
    required List<OrderModel> orders,
    required List<OrderItemModel> items,
    required List<ShiftModel> shifts,
    required Map<String, String> staffNames,
    int bestSellerLimit = 10,
  }) {
    num gross = 0, discount = 0, tax = 0, service = 0;
    var qrCount = 0, posCount = 0;
    num qrRev = 0, posRev = 0;
    final pay = <String, num>{};
    // Tren harian: key = tanggal (date-only lokal).
    final daily = <String, DailyPoint>{};

    String dayKey(DateTime d) {
      final local = d.toLocal();
      return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')}';
    }

    for (final o in orders) {
      gross += o.grandTotal;
      discount += o.discountAmount;
      tax += o.taxAmount;
      service += o.serviceChargeAmount;

      if (o.isFromQr) {
        qrCount++;
        qrRev += o.grandTotal;
      } else {
        posCount++;
        posRev += o.grandTotal;
      }

      final method = (o.paymentMethod ?? 'lainnya').toLowerCase();
      pay[method] = (pay[method] ?? 0) + o.grandTotal;

      final local = o.createdAt.toLocal();
      final dk = dayKey(o.createdAt);
      final prev = daily[dk];
      daily[dk] = DailyPoint(
        date: DateTime(local.year, local.month, local.day),
        revenue: (prev?.revenue ?? 0) + o.grandTotal,
        orders: (prev?.orders ?? 0) + 1,
      );
    }

    // Isi hari kosong dalam rentang agar grafik kontinu.
    final trend = <DailyPoint>[];
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    // Batasi maksimum 92 titik agar tidak membebani; kalau rentang lebih
    // panjang, hanya titik yang ada data yang ditampilkan.
    final totalDays = end.difference(start).inDays + 1;
    if (totalDays > 0 && totalDays <= 92) {
      for (var i = 0; i < totalDays; i++) {
        final d = start.add(Duration(days: i));
        final p = daily[dayKey(d)];
        trend.add(p ??
            DailyPoint(date: d, revenue: 0, orders: 0));
      }
    } else {
      final keys = daily.keys.toList()..sort();
      for (final k in keys) {
        trend.add(daily[k]!);
      }
    }

    // Best sellers: agregasi per nama menu.
    final byName = <String, BestSeller>{};
    for (final i in items) {
      final key = i.menuName;
      final existing = byName[key];
      if (existing == null) {
        byName[key] = BestSeller(
          name: key,
          quantity: i.quantity,
          revenue: i.subtotal,
        );
      } else {
        byName[key] = BestSeller(
          name: key,
          quantity: existing.quantity + i.quantity,
          revenue: existing.revenue + i.subtotal,
        );
      }
    }
    final best = byName.values.toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));
    final bestLimited =
        best.length > bestSellerLimit ? best.sublist(0, bestSellerLimit) : best;

    // Rekap shift (urut terbaru dulu).
    final recaps = shifts.map((s) {
      final expected = s.expectedCash ?? 0;
      final actual = s.closingCashActual ?? 0;
      return ShiftRecap(
        shiftId: s.id.toString(),
        cashierName: staffNames[s.cashierId] ?? 'Staf',
        openedAt: s.openedAt,
        closedAt: s.closedAt,
        openingCash: s.openingCash,
        expectedCash: expected,
        actualCash: actual,
        difference: s.difference ?? (actual - expected),
      );
    }).toList()
      ..sort((a, b) => (b.closedAt ?? b.openedAt)
          .compareTo(a.closedAt ?? a.openedAt));

    return SalesReport(
      from: from,
      to: to,
      totalOrders: orders.length,
      grossRevenue: gross,
      totalDiscount: discount,
      totalTax: tax,
      totalService: service,
      averageOrderValue:
          orders.isEmpty ? 0 : (gross / orders.length).round(),
      qrOrders: qrCount,
      qrRevenue: qrRev,
      posOrders: posCount,
      posRevenue: posRev,
      paymentBreakdown: pay,
      bestSellers: bestLimited,
      shifts: recaps,
      dailyTrend: trend,
    );
  }
}
