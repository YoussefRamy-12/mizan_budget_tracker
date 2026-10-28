import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/analytics/domain/calculations/analytics_calculator.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  group('AnalyticsCalculator', () {
    final now = DateTime(2026, 10, 15);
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
          title: 'Coffee',
          categoryId: 'food',
          amount: 100,
          type: TxType.expense,
          date: now),
      MoneyTransaction(
          id: '3',
          title: 'Lunch',
          categoryId: 'food',
          amount: 300,
          type: TxType.expense,
          date: now),
      MoneyTransaction(
          id: '4',
          title: 'Bus',
          categoryId: 'transport',
          amount: 100,
          type: TxType.expense,
          date: now),
    ];

    test('calculateExpensesByCategory groups expenses by categoryId', () {
      final grouped =
          AnalyticsCalculator.calculateExpensesByCategory(transactions);
      expect(grouped['food'], 400.0);
      expect(grouped['transport'], 100.0);
      expect(grouped.containsKey('income'), isFalse);
    });

    test('rankCategoryExpenses sorts categories descending by total spend', () {
      final grouped =
          AnalyticsCalculator.calculateExpensesByCategory(transactions);
      final ranked = AnalyticsCalculator.rankCategoryExpenses(grouped);
      expect(ranked.first.key, 'food');
      expect(ranked.first.value, 400.0);
      expect(ranked.last.key, 'transport');
      expect(ranked.last.value, 100.0);
    });

    test('calculateSavingsRate computes correct percentage', () {
      expect(AnalyticsCalculator.calculateSavingsRate(10000, 5000), 50.0);
      expect(AnalyticsCalculator.calculateSavingsRate(10000, 10000), 0.0);
      expect(AnalyticsCalculator.calculateSavingsRate(0, 1000), 0.0);
      expect(AnalyticsCalculator.calculateSavingsRate(1000, 2000), -100.0);
    });

    test('daysInMonth handles 30, 31, and 28/29 days correctly', () {
      expect(AnalyticsCalculator.daysInMonth(DateTime(2026, 10)), 31);
      expect(AnalyticsCalculator.daysInMonth(DateTime(2026, 9)), 30);
      expect(AnalyticsCalculator.daysInMonth(DateTime(2026, 2)), 28);
    });

    test(
        'elapsedDays returns day for current month and total days for past month',
        () {
      final currentMonth = DateTime(2026, 10);
      final fixedToday = DateTime(2026, 10, 15);
      expect(AnalyticsCalculator.elapsedDays(currentMonth, fixedToday), 15);

      final pastMonth = DateTime(2026, 9);
      expect(AnalyticsCalculator.elapsedDays(pastMonth, fixedToday), 30);
    });

    test('calculateDailyAverage divides expenses by elapsed days', () {
      expect(AnalyticsCalculator.calculateDailyAverage(1500, 15), 100.0);
      expect(AnalyticsCalculator.calculateDailyAverage(1500, 0), 0.0);
    });

    test('calculateProjectedSpend extrapolates to end of month', () {
      expect(AnalyticsCalculator.calculateProjectedSpend(1500, 15, 30), 3000.0);
      expect(AnalyticsCalculator.calculateProjectedSpend(1500, 0, 30), 1500.0);
    });

    test('calculateNetCashFlow computes income - expenses', () {
      expect(AnalyticsCalculator.calculateNetCashFlow(10000, 4500), 5500.0);
    });
  });
}
