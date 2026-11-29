import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/budgets/domain/calculations/budget_calculator.dart';
import 'package:budget_glass/features/analytics/domain/calculations/analytics_calculator.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  test('budget totals accumulate exact integer piastres', () {
    final categories = [
      const BudgetCategory.minorUnits(
          id: 'a',
          name: 'A',
          iconCode: 1,
          colorValue: 1,
          monthlyLimitMinorUnits: 10),
      const BudgetCategory.minorUnits(
          id: 'b',
          name: 'B',
          iconCode: 2,
          colorValue: 2,
          monthlyLimitMinorUnits: 20),
    ];
    final transactions = List.generate(
        300,
        (i) => MoneyTransaction.minorUnits(
            id: 't$i',
            title: 'Small',
            categoryId: 'a',
            amountMinorUnits: 1,
            type: TxType.expense,
            date: DateTime(2026, 10, 1)));
    expect(BudgetCalculator.calculateTotalBudgetMinorUnits(categories), 30);
    expect(
        BudgetCalculator.calculateTotalExpensesMinorUnits(transactions), 300);
    expect(
        BudgetCalculator.calculateCategoryExpensesMinorUnits(transactions, 'a'),
        300);
  });

  test('analytics groups expense minor units without decimal accumulation', () {
    final transactions = List.generate(
        1000,
        (i) => MoneyTransaction.minorUnits(
            id: 't$i',
            title: 'Cent',
            categoryId: 'food',
            amountMinorUnits: 1,
            type: TxType.expense,
            date: DateTime(2026, 10, 1)));
    expect(
        AnalyticsCalculator.calculateExpensesByCategoryMinorUnits(
            transactions)['food'],
        1000);
    expect(
        AnalyticsCalculator.calculateExpensesByCategory(transactions)['food'],
        10.0);
    expect(AnalyticsCalculator.calculateDailyAverageMinorUnits(101, 2), 51);
    expect(AnalyticsCalculator.calculateProjectedSpendMinorUnits(101, 2, 30),
        1515);
    expect(AnalyticsCalculator.calculateNetCashFlowMinorUnits(1000, 250), 750);
    expect(AnalyticsCalculator.calculateSavingsRateMinorUnits(1000, 250), 75.0);
  });
}
