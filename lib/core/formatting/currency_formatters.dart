import 'package:intl/intl.dart';
import '../money/money_units.dart';

abstract final class CurrencyFormatters {
  static final NumberFormat _wholeFormat = NumberFormat('#,##0', 'en_US');

  /// Formats an EGP value. Conversion to integer piastres happens before
  /// formatting so binary floating-point artifacts never leak into display.
  static String formatEgp(num egp) => formatMinorUnits(MoneyUnits.fromEgp(egp));

  static String formatMinorUnits(int minorUnits) {
    final negative = minorUnits < 0;
    final absolute = minorUnits.abs();
    final pounds = absolute ~/ 100;
    final piastres = absolute % 100;
    final fraction = piastres == 0
        ? ''
        : '.${piastres.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '')}';
    return 'EGP ${negative ? '-' : ''}${_wholeFormat.format(pounds)}$fraction';
  }
}
