import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../budgets/domain/calculations/budget_calculator.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../../onboarding/presentation/providers/quick_setup_providers.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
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
  final income = BudgetCalculator.calculateTotalIncomeMinorUnits(transactions);
  if (income <= 0) return 0;

  final stored = ref.watch(quickSetupStateProvider).valueOrNull;
  final plan = stored?.settings['plan'];
  if (plan is Map && plan['buckets'] is List) {
    final savingCategoryIds = <String>{};
    for (final item in plan['buckets'] as List) {
      if (item is Map &&
          item['type'] == 'saving' &&
          item['categoryIds'] is List) {
        savingCategoryIds
            .addAll((item['categoryIds'] as List).whereType<String>());
      }
    }
    final savedMinor =
        AnalyticsCalculator.calculateSavingContributionsMinorUnits(
            transactions, savingCategoryIds);
    return AnalyticsCalculator.calculateContributionSavingsRateMinorUnits(
      income,
      savedMinor,
    );
  }

  // Existing installations without a plan retain the legacy net-cash-flow
  // calculation until they create a classified budget plan.
  return AnalyticsCalculator.calculateSavingsRateMinorUnits(
    income,
    BudgetCalculator.calculateTotalExpensesMinorUnits(transactions),
  );
});

final dailyAverageExpenseProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final transactions = ref.watch(monthTransactionsProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(
    month,
    ref.watch(safeToSpendClockProvider)(),
  );
  final minor = AnalyticsCalculator.calculateDailyAverageMinorUnits(
      BudgetCalculator.calculateTotalExpensesMinorUnits(transactions), elapsed);
  return minor / 100;
});

final projectedMonthlySpendProvider = Provider<double>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final transactions = ref.watch(monthTransactionsProvider);
  final elapsed = AnalyticsCalculator.elapsedDays(
    month,
    ref.watch(safeToSpendClockProvider)(),
  );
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
