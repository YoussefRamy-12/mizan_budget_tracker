import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../budgets/domain/calculations/budget_calculator.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/calculations/analytics_calculator.dart';

final rankedCategoryExpensesProvider =
    Provider<List<MapEntry<String, double>>>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  final groups =
      AnalyticsCalculator.calculateExpensesByCategoryMinorUnits(transactions);
  return AnalyticsCalculator.rankCategoryExpensesMinorUnits(groups)
      .map((entry) => MapEntry(entry.key, entry.value / 100))
      .toList();
});

final savingsRateProvider = Provider<double>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  return AnalyticsCalculator.calculateSavingsRateMinorUnits(
    BudgetCalculator.calculateTotalIncomeMinorUnits(transactions),
    BudgetCalculator.calculateTotalExpensesMinorUnits(transactions),
  );
});

final dailyAverageExpenseProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final transactions = ref.watch(monthTransactionsProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(month);
  final minor = AnalyticsCalculator.calculateDailyAverageMinorUnits(
      BudgetCalculator.calculateTotalExpensesMinorUnits(transactions), elapsed);
  return minor / 100;
});

final projectedMonthlySpendProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final transactions = ref.watch(monthTransactionsProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(month);
  final days = AnalyticsCalculator.daysInMonth(month);
  final minor = AnalyticsCalculator.calculateProjectedSpendMinorUnits(
      BudgetCalculator.calculateTotalExpensesMinorUnits(transactions),
      elapsed,
      days);
  return minor / 100;
});

final netCashFlowProvider = Provider<double>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  return AnalyticsCalculator.calculateNetCashFlowMinorUnits(
        BudgetCalculator.calculateTotalIncomeMinorUnits(transactions),
        BudgetCalculator.calculateTotalExpensesMinorUnits(transactions),
      ) /
      100;
});
