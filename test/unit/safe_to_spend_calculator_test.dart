import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/safe_to_spend_calculator.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

BudgetCategory category(String id, int limit) => BudgetCategory.minorUnits(
      id: id,
      name: id,
      iconCode: 0,
      colorValue: 0,
      monthlyLimitMinorUnits: limit,
    );

MoneyTransaction expense(
        String id, String categoryId, int amount, DateTime date) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: id,
      categoryId: categoryId,
      amountMinorUnits: amount,
      type: TxType.expense,
      date: date,
      note: '',
    );

void main() {
  final today = DateTime(2026, 12, 10);
  final plan = <String, dynamic>{
    'buckets': [
      {
        'type': 'spending',
        'categoryIds': ['food', 'transport']
      },
      {
        'type': 'saving',
        'categoryIds': ['savings']
      },
    ],
  };

  test('divides remaining spending budget by days including today', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 30000), category('savings', 50000)],
      transactions: [expense('e1', 'food', 10000, today)],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.status, SafeToSpendStatus.available);
    expect(result.remainingDays, 22);
    expect(result.amountMinorUnits, 909);
  });

  test('counts only categories assigned to spending buckets', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 30000), category('savings', 50000)],
      transactions: [
        expense('e1', 'food', 5000, today),
        expense('e2', 'savings', 40000, today),
      ],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.budgetMinorUnits, 30000);
    expect(result.spentMinorUnits, 5000);
  });

  test('returns calm overspent status without a negative amount', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 10000)],
      transactions: [expense('e1', 'food', 12000, today)],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.status, SafeToSpendStatus.overspent);
    expect(result.amountMinorUnits, isNull);
    expect(result.label, contains('over this spending budget'));
  });

  test('includes the final day and never divides by zero', () {
    final lastDay = DateTime(2026, 12, 31);
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 10000)],
      transactions: const [],
      plan: plan,
      selectedMonth: lastDay,
      today: lastDay,
    );
    expect(result.remainingDays, 1);
    expect(result.amountMinorUnits, 10000);
  });

  test('shows an explanation when no spending budget exists', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('savings', 50000)],
      transactions: const [],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.status, SafeToSpendStatus.noBudget);
    expect(result.amountMinorUnits, isNull);
  });

  test(
      'uses all categories with monthly limits for migrated users without a plan',
      () {
    final result = SafeToSpendCalculator.calculate(
      categories: [
        category('food', 30000),
        category('transport', 20000),
        category('uncapped', 0),
      ],
      transactions: [
        expense('food-expense', 'food', 5000, today),
        expense('transport-expense', 'transport', 3000, today),
        expense('uncapped-expense', 'uncapped', 9000, today),
      ],
      plan: null,
      selectedMonth: today,
      today: today,
    );

    expect(result.status, SafeToSpendStatus.available);
    expect(result.budgetMinorUnits, 50000);
    expect(result.spentMinorUnits, 8000);
    expect(result.remainingDays, 22);
    expect(result.amountMinorUnits, 1909);
  });

  test('uses a distinct label for past and future months', () {
    final past = SafeToSpendCalculator.calculate(
      categories: [category('food', 10000)],
      transactions: const [],
      plan: plan,
      selectedMonth: DateTime(2026, 11),
      today: today,
    );
    final future = SafeToSpendCalculator.calculate(
      categories: [category('food', 10000)],
      transactions: const [],
      plan: plan,
      selectedMonth: DateTime(2027, 1),
      today: today,
    );
    expect(past.status, SafeToSpendStatus.pastMonth);
    expect(future.status, SafeToSpendStatus.futureMonth);
    expect(past.label, isNot(future.label));
  });

  test('ignores transactions outside the selected month', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 30000)],
      transactions: [
        expense('old', 'food', 20000, DateTime(2026, 11, 30)),
        expense('new', 'food', 5000, today),
      ],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.spentMinorUnits, 5000);
  });

  test('returns zero daily amount when budget is exactly exhausted', () {
    final result = SafeToSpendCalculator.calculate(
      categories: [category('food', 10000)],
      transactions: [expense('e1', 'food', 10000, today)],
      plan: plan,
      selectedMonth: today,
      today: today,
    );
    expect(result.status, SafeToSpendStatus.exhausted);
    expect(result.amountMinorUnits, 0);
  });
}
