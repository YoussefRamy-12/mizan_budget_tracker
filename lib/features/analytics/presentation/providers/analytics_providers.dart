import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../budgets/presentation/providers/budget_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/calculations/analytics_calculator.dart';

final rankedCategoryExpensesProvider =
    Provider<List<MapEntry<String, double>>>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  final grouped = AnalyticsCalculator.calculateExpensesByCategory(transactions);
  return AnalyticsCalculator.rankCategoryExpenses(grouped);
});

final savingsRateProvider = Provider<double>((ref) {
  final income = ref.watch(monthIncomeProvider);
  final expenses = ref.watch(monthExpensesProvider);
  return AnalyticsCalculator.calculateSavingsRate(income, expenses);
});

final dailyAverageExpenseProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final expenses = ref.watch(monthExpensesProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(month);
  return AnalyticsCalculator.calculateDailyAverage(expenses, elapsed);
});

final projectedMonthlySpendProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final expenses = ref.watch(monthExpensesProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(month);
  final totalDays = AnalyticsCalculator.daysInMonth(month);
  return AnalyticsCalculator.calculateProjectedSpend(
      expenses, elapsed, totalDays);
});

final netCashFlowProvider = Provider<double>((ref) {
  final income = ref.watch(monthIncomeProvider);
  final expenses = ref.watch(monthExpensesProvider);
  return AnalyticsCalculator.calculateNetCashFlow(income, expenses);
});
