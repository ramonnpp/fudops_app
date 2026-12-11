import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Ilustrasi top-down meja + kursi realistis berdasarkan kapasitas.
///
/// - Kapasitas 2: meja bundar/ringkas, 2 kursi berhadapan (atas-bawah)
/// - Kapasitas 4: meja persegi, 4 kursi di sekeliling sisi
/// - Kapasitas 6+: meja panjang, kursi merata di dua sisi panjang
class RealisticTableWidget extends StatelessWidget {
  final int capacity;
  final bool occupied;
  final bool billing;
  final String tableNumber;
  final String? durationLabel;

  const RealisticTableWidget({
    super.key,
    this.capacity = 4,
    this.occupied = false,
    this.billing = false,
    this.tableNumber = '',
    this.durationLabel,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, double.infinity),
      painter: _TablePainter(
        capacity: capacity,
        occupied: occupied || billing,
        billing: billing,
        tableNumber: tableNumber,
        durationLabel: durationLabel,
      ),
    );
  }
}

class _TablePainter extends CustomPainter {
  final int capacity;
  final bool occupied;
  final bool billing;
  final String tableNumber;
  final String? durationLabel;

  _TablePainter({
    required this.capacity,
    required this.occupied,
    required this.billing,
    required this.tableNumber,
    this.durationLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Warna status
    final tableColor = occupied
        ? (billing ? AppTheme.danger : AppTheme.primary)
        : Colors.white;
    final tableBorderColor = occupied
        ? (billing ? AppTheme.danger : AppTheme.primary)
        : AppTheme.border;
    final chairColor = occupied
        ? (billing ? AppTheme.danger.withValues(alpha: 0.7) : AppTheme.primary)
        : const Color(0xFFCBD5E1);

    // Proporsi lebar meja vs lebar kartu
    final tableW = size.width * 0.52;
    final tableH = size.height * 0.40;

    // Pilih bentuk berdasarkan kapasitas
    final isRound = capacity <= 2;
    final isLong = capacity >= 6;

    // Gambar kursi dulu (di belakang meja)
    _drawChairs(canvas, size, chairColor, isRound, isLong);

    // Gambar meja
    final center = Offset(size.width / 2, size.height / 2);
    if (isRound) {
      // Meja bundar
      final radius = (tableW < tableH ? tableW : tableH) * 0.5;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = tableColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = tableBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    } else {
      // Meja persegi / panjang
      final grad = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: occupied
            ? [tableColor, tableColor.withValues(alpha: 0.85)]
            : [tableColor, const Color(0xFFF8FAFC)],
      );
      final rect = Rect.fromCenter(
        center: center,
        width: isLong ? size.width * 0.66 : tableW,
        height: tableH,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = grad.createShader(rect)
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = tableBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // Nomor meja di tengah meja
    final textPainter = TextPainter(
      text: TextSpan(
        text: tableNumber,
        style: TextStyle(
          color:
              occupied ? Colors.white : AppTheme.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  void _drawChairs(Canvas canvas, Size size, Color color, bool isRound, bool isLong) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    double side = size.width * 0.10;
    double gap = isLong ? size.width * 0.16 : size.width * 0.13;

    if (capacity <= 2) {
      // 2 kursi: atas & bawah meja bundar
      _drawChairRounded(canvas, Offset(cx, cy - size.height * 0.27), side, color);
      _drawChairRounded(canvas, Offset(cx, cy + size.height * 0.27), side, color);
    } else if (capacity <= 4) {
      // 4 kursi: atas, bawah, kiri, kanan
      _drawChairRounded(canvas, Offset(cx, cy - size.height * 0.27), side, color);
      _drawChairRounded(canvas, Offset(cx, cy + size.height * 0.27), side, color);
      _drawChairRounded(canvas, Offset(cx - size.width * 0.27, cy), side, color);
      _drawChairRounded(canvas, Offset(cx + size.width * 0.27, cy), side, color);
    } else {
      // 6-8+: baris kursi atas-bawah
      final perSide = capacity ~/ 2;
      for (var i = 0; i < perSide; i++) {
        // Atas
        _drawChairRounded(
          canvas,
          Offset(cx - gap * (perSide - 1) / 2 + gap * i, cy - size.height * 0.27),
          side * 0.85,
          color,
        );
        // Bawah
        _drawChairRounded(
          canvas,
          Offset(cx - gap * (perSide - 1) / 2 + gap * i, cy + size.height * 0.27),
          side * 0.85,
          color,
        );
      }
    }
  }

  void _drawChairRounded(Canvas canvas, Offset center, double side, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: side, height: side * 0.8),
      const Radius.circular(6),
    );
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _TablePainter oldDelegate) {
    return oldDelegate.capacity != capacity ||
        oldDelegate.occupied != occupied ||
        oldDelegate.billing != billing ||
        oldDelegate.tableNumber != tableNumber ||
        oldDelegate.durationLabel != durationLabel;
  }
}
