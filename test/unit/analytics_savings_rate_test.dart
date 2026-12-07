import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/analytics/domain/calculations/analytics_calculator.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  test('savings rate counts actual Savings and Investments contributions only',
      () {
    final transactions = [
      MoneyTransaction.minorUnits(
        id: 'salary',
        title: 'Salary',
        categoryId: 'income',
        amountMinorUnits: 2000000,
        type: TxType.income,
        date: DateTime(2026, 12, 1),
      ),
      MoneyTransaction.minorUnits(
        id: 'savings-transfer',
        title: 'Savings transfer',
        categoryId: 'savings',
        amountMinorUnits: 200000,
        type: TxType.expense,
        date: DateTime(2026, 12, 2),
        goalId: 'goal-1',
      ),
      MoneyTransaction.minorUnits(
        id: 'investment',
        title: 'Investment contribution',
        categoryId: 'investments',
        amountMinorUnits: 100000,
        type: TxType.expense,
        date: DateTime(2026, 12, 3),
      ),
      MoneyTransaction.minorUnits(
        id: 'giving',
        title: 'Donation',
        categoryId: 'giving',
        amountMinorUnits: 50000,
        type: TxType.expense,
        date: DateTime(2026, 12, 4),
      ),
    ];

    final saved = AnalyticsCalculator.calculateSavingContributionsMinorUnits(
      transactions,
      {'savings', 'investments'},
    );
    expect(saved, 300000);
    expect(
      AnalyticsCalculator.calculateContributionSavingsRateMinorUnits(
        2000000,
        saved,
      ),
      15,
    );
  });
}
