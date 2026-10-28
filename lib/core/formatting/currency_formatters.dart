import 'package:intl/intl.dart';

abstract final class CurrencyFormatters {
  static final NumberFormat _moneyFormat = NumberFormat('#,##0.##', 'en_US');

  static String formatEgp(double value) {
    return 'EGP ${_moneyFormat.format(value)}';
  }
}
