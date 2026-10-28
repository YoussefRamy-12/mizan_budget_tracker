import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

abstract final class AnalyticsCalculator {
  static Map<String, double> calculateExpensesByCategory(
    List<MoneyTransaction> transactions,
  ) {
    final groups = <String, double>{};
    for (final t in transactions) {
      if (t.type == TxType.expense) {
        groups[t.categoryId] = (groups[t.categoryId] ?? 0.0) + t.amount;
      }
    }
    return groups;
  }

  static List<MapEntry<String, double>> rankCategoryExpenses(
    Map<String, double> categoryExpenses,
  ) {
    final list = categoryExpenses.entries.toList();
    list.sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  static double calculateSavingsRate(double income, double expenses) {
    if (income <= 0) return 0.0;
    return (income - expenses) / income * 100;
  }

  static int daysInMonth(DateTime month) {
    return DateTime(month.year, month.month + 1, 0).day;
  }

  static int elapsedDays(DateTime month, [DateTime? currentDate]) {
    final now = currentDate ?? DateTime.now();
    final totalDays = daysInMonth(month);
    if (now.year == month.year && now.month == month.month) {
      return now.day;
    }
    return totalDays;
  }

  static double calculateDailyAverage(double totalExpenses, int elapsed) {
    if (elapsed <= 0) return 0.0;
    return totalExpenses / elapsed;
  }

  static double calculateProjectedSpend(
    double totalExpenses,
    int elapsed,
    int totalDays,
  ) {
    if (elapsed <= 0) return totalExpenses;
    return (totalExpenses / elapsed) * totalDays;
  }

  static double calculateNetCashFlow(double income, double expenses) {
    return income - expenses;
  }
}
