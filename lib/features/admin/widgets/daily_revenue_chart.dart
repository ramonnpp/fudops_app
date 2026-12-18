import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../models/sales_report_model.dart';

/// Grafik batang omzet per hari — tanpa dependency, pakai CustomPaint.
class DailyRevenueChart extends StatelessWidget {
  final List<DailyPoint> points;

  /// Tinggi area grafik (tanpa label).
  final double height;
  const DailyRevenueChart({
    super.key,
    required this.points,
    this.height = 160,
  });

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox(
        height: 80,
        child: Center(
          child: Text('Belum ada data',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary)),
        ),
      );
    }
    final maxRev = points.fold<num>(0, (m, p) => p.revenue > m ? p.revenue : m);
    final total = points.fold<num>(0, (s, p) => s + p.revenue);
    final peak = points.reduce((a, b) => a.revenue >= b.revenue ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              CurrencyHelper.formatIDR(total),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            Text(
              '• puncak ${_shortDate(peak.date)}: ${CurrencyHelper.formatIDR(peak.revenue)}',
              style: const TextStyle(
                  fontSize: 11.5, color: AppTheme.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: CustomPaint(
            size: Size.infinite,
            painter: _BarChartPainter(
              points: points,
              maxValue: maxRev == 0 ? 1 : maxRev.toDouble(),
            ),
          ),
        ),
      ],
    );
  }

  String _shortDate(DateTime d) => '${d.day}/${d.month}';
}

class _BarChartPainter extends CustomPainter {
  final List<DailyPoint> points;
  final double maxValue;

  _BarChartPainter({required this.points, required this.maxValue});

  @override
  void paint(Canvas canvas, Size size) {
    // Area label bawah untuk tanggal.
    const labelH = 18.0;
    const topPad = 6.0;
    final chartH = size.height - labelH - topPad;
    final chartW = size.width;

    // Garis bantu horizontal (3 tingkat)
    final gridPaint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + chartH * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
    }

    final n = points.length;
    if (n == 0 || chartH <= 0) return;

    // Hitung lebar batang & spasi.
    final slot = chartW / n;
    final barW = (slot * 0.62).clamp(2.0, 26.0);

    final barPaint = Paint()..color = AppTheme.primary;
    final peakPaint = Paint()..color = AppTheme.accent;

    // Cari indeks puncak untuk pewarnaan.
    var peakIdx = 0;
    for (var i = 1; i < n; i++) {
      if (points[i].revenue > points[peakIdx].revenue) peakIdx = i;
    }

    final labelStyle = TextStyle(
      color: AppTheme.textSecondary,
      fontSize: n > 16 ? 8.5 : 10,
    );

    for (var i = 0; i < n; i++) {
      final p = points[i];
      final cx = slot * i + slot / 2;
      final ratio = maxValue <= 0 ? 0.0 : (p.revenue / maxValue).clamp(0.0, 1.0);
      final barH = chartH * ratio;
      final top = topPad + (chartH - barH);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - barW / 2, top, barW, barH),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, i == peakIdx ? peakPaint : barPaint);

      // Label tanggal — hanya untuk sebagian titik agar tidak tumpang tindih.
      final step = n > 12 ? (n / 6).ceil() : 1;
      if (i % step == 0 || i == n - 1) {
        final tp = TextPainter(
          text: TextSpan(text: '${p.date.day}', style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(cx - tp.width / 2, size.height - labelH + 4),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter old) =>
      old.points != points || old.maxValue != maxValue;
}
