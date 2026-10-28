import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/calculations/budget_calculator.dart';

final totalBudgetLimitProvider = Provider<double>((ref) {
  final categories = ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
  return BudgetCalculator.calculateTotalBudget(categories);
});

final monthExpensesProvider = Provider<double>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  return BudgetCalculator.calculateTotalExpenses(transactions);
});

final monthIncomeProvider = Provider<double>((ref) {
  final transactions = ref.watch(monthTransactionsProvider);
  return BudgetCalculator.calculateTotalIncome(transactions);
});

final remainingBudgetProvider = Provider<double>((ref) {
  final totalBudget = ref.watch(totalBudgetLimitProvider);
  final expenses = ref.watch(monthExpensesProvider);
  return BudgetCalculator.calculateRemaining(totalBudget, expenses);
});

final budgetSpentPercentageProvider = Provider<double>((ref) {
  final totalBudget = ref.watch(totalBudgetLimitProvider);
  final expenses = ref.watch(monthExpensesProvider);
  return BudgetCalculator.calculateSpentPercentage(totalBudget, expenses);
});
