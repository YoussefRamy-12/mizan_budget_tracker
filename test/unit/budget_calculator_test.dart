import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/budgets/domain/calculations/budget_calculator.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  group('BudgetCalculator', () {
    final categories = [
      const BudgetCategory(
          id: 'food',
          name: 'Food',
          iconCode: 1,
          colorValue: 1,
          monthlyLimit: 3000),
      const BudgetCategory(
          id: 'transport',
          name: 'Transport',
          iconCode: 2,
          colorValue: 2,
          monthlyLimit: 1500),
    ];

    final now = DateTime(2026, 10, 20);
    final transactions = [
      MoneyTransaction(
          id: '1',
          title: 'Salary',
          categoryId: 'income',
          amount: 10000,
          type: TxType.income,
          date: now),
      MoneyTransaction(
          id: '2',
          title: 'Groceries',
          categoryId: 'food',
          amount: 800,
          type: TxType.expense,
          date: now),
      MoneyTransaction(
          id: '3',
          title: 'Bus pass',
          categoryId: 'transport',
          amount: 200,
          type: TxType.expense,
          date: now),
      MoneyTransaction(
          id: '4',
          title: 'Dinner',
          categoryId: 'food',
          amount: 500,
          type: TxType.expense,
          date: now),
    ];

    test('calculateTotalBudget sums limits across categories', () {
      expect(BudgetCalculator.calculateTotalBudget(categories), 4500.0);
    });

    test('calculateTotalIncome sums income transactions', () {
      expect(BudgetCalculator.calculateTotalIncome(transactions), 10000.0);
    });

    test('calculateTotalExpenses sums expense transactions', () {
      expect(BudgetCalculator.calculateTotalExpenses(transactions), 1500.0);
    });

    test('calculateRemaining computes budgetTotal - expenses', () {
      expect(BudgetCalculator.calculateRemaining(4500, 1500), 3000.0);
      expect(BudgetCalculator.calculateRemaining(1000, 1500), -500.0);
    });

    test(
        'calculateSpentPercentage clamps to [0.0, 1.0] and handles zero budget',
        () {
      expect(BudgetCalculator.calculateSpentPercentage(4500, 1500),
          closeTo(0.3333, 0.001));
      expect(BudgetCalculator.calculateSpentPercentage(1000, 2000), 1.0);
      expect(BudgetCalculator.calculateSpentPercentage(0, 500), 0.0);
    });

    test('calculateCategoryExpenses filters by category', () {
      expect(BudgetCalculator.calculateCategoryExpenses(transactions, 'food'),
          1300.0);
      expect(
          BudgetCalculator.calculateCategoryExpenses(transactions, 'transport'),
          200.0);
      expect(
          BudgetCalculator.calculateCategoryExpenses(
              transactions, 'non_existent'),
          0.0);
    });

    test(
        'isCategoryOverBudget returns true only when limit > 0 and used > limit',
        () {
      expect(BudgetCalculator.isCategoryOverBudget(1000, 1200), isTrue);
      expect(BudgetCalculator.isCategoryOverBudget(1000, 1000), isFalse);
      expect(BudgetCalculator.isCategoryOverBudget(1000, 800), isFalse);
      expect(BudgetCalculator.isCategoryOverBudget(0, 500), isFalse);
    });
  });
}
