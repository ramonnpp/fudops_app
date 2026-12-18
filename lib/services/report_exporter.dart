import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import '../models/sales_report_model.dart';

/// Generator file laporan (CSV & PDF) — murni, tanpa I/O
/// sehingga mudah diuji.
class ReportExporter {
  static final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static final _dateFmt = DateFormat('dd/MM/yyyy');
  static final _dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');

  static String _money(num v) => _currency.format(v);

  static String _periodLabel(SalesReport r) {
    if (r.from.year == r.to.year &&
        r.from.month == r.to.month &&
        r.from.day == r.to.day) {
      return _dateFmt.format(r.from);
    }
    return '${_dateFmt.format(r.from)} - ${_dateFmt.format(r.to)}';
  }

  // ==========================================================
  // CSV
  // ==========================================================
  /// Hasilkan CSV 3 bagian (Ringkasan, Kanal, Metode Bayar, Best Seller, Shift).
  static String buildCsv(SalesReport r) {
    final b = StringBuffer();
    void row(List<String> cells) {
      b.writeln(cells.map(_csvCell).join(','));
    }

    // 1. Ringkasan
    row(['LAPORAN PENJUALAN FUDOPS']);
    row(['Periode', _periodLabel(r)]);
    row([]);
    row(['RINGKASAN']);
    row(['Metrik', 'Nilai']);
    row(['Omzet', _money(r.grossRevenue)]);
    row(['Total Transaksi', '${r.totalOrders}']);
    row(['Rata-rata Belanja (AOV)', _money(r.averageOrderValue)]);
    row(['Total Diskon', _money(r.totalDiscount)]);
    row(['Total Pajak', _money(r.totalTax)]);
    row(['Total Service', _money(r.totalService)]);
    row([]);

    // 2. Kanal order
    row(['KANAL ORDER']);
    row(['Kanal', 'Order', 'Omzet']);
    row(['QR Self-Order', '${r.qrOrders}', _money(r.qrRevenue)]);
    row(['Input Kasir', '${r.posOrders}', _money(r.posRevenue)]);
    row([]);

    // 3. Metode bayar
    row(['METODE PEMBAYARAN']);
    row(['Metode', 'Omzet']);
    final payKeys = r.paymentBreakdown.keys.toList()
      ..sort((a, b) => r.paymentBreakdown[b]!.compareTo(r.paymentBreakdown[a]!));
    for (final k in payKeys) {
      row([_methodLabel(k), _money(r.paymentBreakdown[k]!)]);
    }
    row([]);

    // 4. Best seller
    row(['MENU TERLARIS']);
    row(['Peringkat', 'Menu', 'Porsi', 'Omzet']);
    for (var i = 0; i < r.bestSellers.length; i++) {
      final s = r.bestSellers[i];
      row(['${i + 1}', s.name, '${s.quantity}', _money(s.revenue)]);
    }
    row([]);

    // 5. Tren harian
    if (r.dailyTrend.isNotEmpty) {
      row(['TREN OMZET HARIAN']);
      row(['Tanggal', 'Order', 'Omzet']);
      for (final p in r.dailyTrend) {
        row([_dateFmt.format(p.date), '${p.orders}', _money(p.revenue)]);
      }
      row([]);
    }

    // 6. Rekap shift
    row(['REKAP SHIFT KASIR']);
    row(['Kasir', 'Buka', 'Tutup', 'Modal', 'Seharusnya', 'Aktual', 'Selisih']);
    for (final s in r.shifts) {
      row([
        s.cashierName,
        _dateTimeFmt.format(s.openedAt),
        s.closedAt != null ? _dateTimeFmt.format(s.closedAt!) : '-',
        _money(s.openingCash),
        _money(s.expectedCash),
        _money(s.actualCash),
        _money(s.difference),
      ]);
    }

    return b.toString();
  }

  static String _csvCell(String v) {
    final needsQuote = v.contains(',') || v.contains('"') || v.contains('\n');
    final escaped = v.replaceAll('"', '""');
    return needsQuote ? '"$escaped"' : escaped;
  }

  static String _methodLabel(String k) {
    switch (k) {
      case 'cash':
        return 'Tunai';
      case 'qris':
        return 'QRIS';
      case 'debit':
        return 'Debit';
      case 'transfer':
        return 'Transfer';
      default:
        return k.isEmpty ? '-' : k[0].toUpperCase() + k.substring(1);
    }
  }

  // ==========================================================
  // PDF
  // ==========================================================
  /// Bangun PDF laporan. [outletName] untuk header struk.
  static Future<Uint8List> buildPdf(
    SalesReport r, {
    String outletName = 'FudOps',
  }) async {
    final doc = pw.Document();
    final accent = PdfColor.fromInt(0xFF034694);
    final light = PdfColor.fromInt(0xFFF8FAFC);

    pw.Widget kv(String k, String v) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(k, style: const pw.TextStyle(fontSize: 10)),
              pw.Text(v,
                  style: pw.TextStyle(
                      fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        );

    pw.Widget sectionTitle(String t) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
          child: pw.Text(t,
              style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: accent)),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: accent,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(outletName,
                    style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white)),
                pw.SizedBox(height: 2),
                pw.Text('Laporan Penjualan • ${_periodLabel(r)}',
                    style: const pw.TextStyle(
                        fontSize: 11, color: PdfColors.white)),
              ],
            ),
          ),

          sectionTitle('RINGKASAN'),
          kv('Omzet', _money(r.grossRevenue)),
          kv('Total Transaksi', '${r.totalOrders}'),
          kv('Rata-rata Belanja (AOV)', _money(r.averageOrderValue)),
          kv('Total Diskon', _money(r.totalDiscount)),
          kv('Total Pajak', _money(r.totalTax)),
          kv('Total Service', _money(r.totalService)),

          sectionTitle('KANAL ORDER'),
          kv('QR Self-Order', '${r.qrOrders} order • ${_money(r.qrRevenue)}'),
          kv('Input Kasir', '${r.posOrders} order • ${_money(r.posRevenue)}'),

          sectionTitle('METODE PEMBAYARAN'),
          for (final k in (r.paymentBreakdown.keys.toList()
            ..sort((a, b) =>
                r.paymentBreakdown[b]!.compareTo(r.paymentBreakdown[a]!))))
            kv(_methodLabel(k), _money(r.paymentBreakdown[k]!)),

          if (r.bestSellers.isNotEmpty) ...[
            sectionTitle('MENU TERLARIS'),
            _table(
              headers: const ['#', 'Menu', 'Porsi', 'Omzet'],
              rows: [
                for (var i = 0; i < r.bestSellers.length; i++)
                  [
                    '${i + 1}',
                    r.bestSellers[i].name,
                    '${r.bestSellers[i].quantity}',
                    _money(r.bestSellers[i].revenue),
                  ],
              ],
              light: light,
            ),
          ],

          if (r.dailyTrend.isNotEmpty) ...[
            sectionTitle('TREN OMZET HARIAN'),
            _table(
              headers: const ['Tanggal', 'Order', 'Omzet'],
              rows: [
                for (final p in r.dailyTrend)
                  [_dateFmt.format(p.date), '${p.orders}', _money(p.revenue)],
              ],
              light: light,
            ),
          ],

          if (r.shifts.isNotEmpty) ...[
            sectionTitle('REKAP SHIFT KASIR'),
            _table(
              headers: const [
                'Kasir',
                'Tutup',
                'Seharusnya',
                'Aktual',
                'Selisih'
              ],
              rows: [
                for (final s in r.shifts)
                  [
                    s.cashierName,
                    s.closedAt != null
                        ? _dateTimeFmt.format(s.closedAt!)
                        : '-',
                    _money(s.expectedCash),
                    _money(s.actualCash),
                    _money(s.difference),
                  ],
              ],
              light: light,
            ),
          ],

          pw.SizedBox(height: 16),
          pw.Text(
            'Dicetak: ${_dateTimeFmt.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
    required PdfColor light,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      headerStyle: pw.TextStyle(
          fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF034694)),
      cellStyle: const pw.TextStyle(fontSize: 9),
      cellAlignment: pw.Alignment.centerLeft,
      oddRowDecoration: pw.BoxDecoration(color: light),
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    );
  }
}
