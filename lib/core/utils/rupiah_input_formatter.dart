import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Format input nominal Rupiah dengan pemisah ribuan otomatis.
/// Contoh: ketik "150000" → otomatis tampil "150.000"
/// Posisi kursor tetap stabil saat insert/delete titik.
class RupiahInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter = NumberFormat.decimalPattern('id_ID');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final oldRaw = _toRawDigits(oldValue.text);
    final newRaw = _toRawDigits(newValue.text);

    if (newRaw.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    if (oldRaw == newRaw) return newValue;

    final number = int.tryParse(newRaw);
    if (number == null) return oldValue;

    final formatted = _formatter.format(number);
    final newCursorPos = _calculateCursorPosition(oldValue, oldRaw, newRaw, formatted);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: newCursorPos.clamp(0, formatted.length),
      ),
    );
  }

  String _toRawDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

  int _calculateCursorPosition(
    TextEditingValue oldValue,
    String oldRaw,
    String newRaw,
    String formatted,
  ) {
    final oldText = oldValue.text;
    final newLen = newRaw.length;
    final rawDiff = newLen - oldRaw.length;

    // Kursor di akhir teks → letakkan di akhir teks terformat
    if (oldValue.selection.baseOffset >= oldText.length || rawDiff > 0) {
      return formatted.length;
    }

    // Hapus karakter: estimasi mundur
    if (rawDiff < 0) {
      // Hitung titik yang hilang saat karakter digit dihapus
      final prefixRaw = oldText.substring(
        0,
        oldValue.selection.baseOffset.clamp(0, oldText.length),
      );
      final formattedPrefix = _formatter.format(
        int.tryParse(newRaw.substring(0, newLen)) ?? 0,
      );
      final dotsInOld = RegExp(r'\.').allMatches(prefixRaw).length;
      final dotsInNew = RegExp(r'\.').allMatches(formattedPrefix).length;
      final newOffset = (oldValue.selection.baseOffset - (dotsInOld - dotsInNew))
          .clamp(0, formatted.length);
      return newOffset;
    }

    return formatted.length;
  }
}

/// Helper: konversi string Rupiah terformat ke integer.
/// Contoh: "150.000" → 150000
int parseRupiahToInt(String formatted) {
  return int.tryParse(formatted.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
}

/// Helper: format integer ke string Rupiah.
/// Contoh: 150000 → "150.000"
String formatRupiah(int amount) {
  return NumberFormat.decimalPattern('id_ID').format(amount);
}
