import 'package:intl/intl.dart';

class CurrencyHelper {
  static String formatIDR(num amount) {
    return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(amount);
  }
}