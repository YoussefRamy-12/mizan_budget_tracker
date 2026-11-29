import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

abstract final class AnalyticsCalculator {
  static Map<String, int> calculateExpensesByCategoryMinorUnits(List<MoneyTransaction> transactions) {
    final groups = <String, int>{};
    for (final t in transactions) {
      if (t.type == TxType.expense) groups[t.categoryId] = (groups[t.categoryId] ?? 0) + t.amountMinorUnits;
    }
    return groups;
  }
  static Map<String, double> calculateExpensesByCategory(List<MoneyTransaction> transactions) =>
      calculateExpensesByCategoryMinorUnits(transactions).map((key, value) => MapEntry(key, value / 100));
  static List<MapEntry<String, double>> rankCategoryExpenses(Map<String, double> expenses) {
    final list = expenses.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }
  static double calculateSavingsRate(double income, double expenses) =>
      income <= 0 ? 0.0 : (income - expenses) / income * 100;
  static int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;
  static int elapsedDays(DateTime month, [DateTime? currentDate]) {
    final now = currentDate ?? DateTime.now();
    final days = daysInMonth(month);
    return now.year == month.year && now.month == month.month ? now.day : days;
  }
  static double calculateDailyAverage(double expenses, int elapsed) => elapsed <= 0 ? 0.0 : expenses / elapsed;
  static double calculateProjectedSpend(double expenses, int elapsed, int totalDays) =>
      elapsed <= 0 ? expenses : expenses / elapsed * totalDays;
  static double calculateNetCashFlow(double income, double expenses) => income - expenses;
}
