import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/safe_to_spend_calculator.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

BudgetCategory cat(String id, int limit) => BudgetCategory.minorUnits(
    id: id,
    name: id,
    iconCode: 0,
    colorValue: 0,
    monthlyLimitMinorUnits: limit);
MoneyTransaction tx(String id, String category, int amount, DateTime date,
        {TxType type = TxType.expense, String? ruleId, DateTime? occurrence}) =>
    MoneyTransaction.minorUnits(
        id: id,
        title: id,
        categoryId: category,
        amountMinorUnits: amount,
        type: type,
        date: date,
        recurringRuleId: ruleId,
        occurrenceDate: occurrence);
RecurringRule rule(String id, DateTime start, DateTime last,
        {int amount = 1000,
        String category = 'food',
        TxType type = TxType.expense,
        bool paused = false,
        DateTime? end,
        RecurrenceFrequency frequency = RecurrenceFrequency.daily}) =>
    RecurringRule(
        id: id,
        type: type,
        amountMinorUnits: amount,
        categoryId: category,
        title: id,
        frequency: frequency,
        startDate: start,
        lastPostedDate: last,
        isPaused: paused,
        endDate: end);
const plan = <String, dynamic>{
  'buckets': [
    {
      'id': 'needs',
      'name': 'Needs',
      'type': 'spending',
      'categoryIds': ['food', 'transport']
    },
    {
      'id': 'wants',
      'name': 'Wants',
      'type': 'spending',
      'categoryIds': ['fun']
    },
    {
      'id': 'savings',
      'name': 'Savings',
      'type': 'saving',
      'categoryIds': ['goal']
    },
  ]
};
SafeToSpendResult calc(DateTime today,
        {List<BudgetCategory> categories = const [],
        List<MoneyTransaction> transactions = const [],
        List<RecurringRule> rules = const [],
        Map<String, dynamic>? p = plan}) =>
    SafeToSpendCalculator(clock: () => today).calculate(
        categories: categories,
        transactions: transactions,
        recurringRules: rules,
        plan: p);

void main() {
  group('SafeToSpendCalculator', () {
    test('remaining period includes today and integer floor', () {
      final r = calc(DateTime(2026, 12, 10),
          categories: [cat('food', 30001)],
          transactions: [tx('before', 'food', 1, DateTime(2026, 12, 9))]);
      expect(r.daysLeft, 22);
      expect(r.remainingAtStartOfToday, 30000);
      expect(r.dailyAllowance, 1363);
      expect(r.status, SafeToSpendStatus.onTrack);
    });
    test('first day handles 28, 29, 30 and 31 day months', () {
      for (final month in [
        DateTime(2025, 2),
        DateTime(2024, 2),
        DateTime(2026, 4),
        DateTime(2026, 1)
      ]) {
        final r = calc(month, categories: [cat('food', 31000)]);
        expect(r.daysLeft, DateTime(month.year, month.month + 1, 0).day);
      }
    });
    test('last day has one day left', () {
      final r = calc(DateTime(2026, 12, 31), categories: [cat('food', 12345)]);
      expect(r.daysLeft, 1);
      expect(r.dailyAllowance, 12345);
    });
    test('no spending budget returns noBudget', () {
      final r = calc(DateTime(2026, 12, 10), categories: [
        cat('goal', 50000)
      ], p: {
        'buckets': [
          {
            'type': 'saving',
            'categoryIds': ['goal']
          }
        ]
      });
      expect(r.status, SafeToSpendStatus.noBudget);
      expect(r.daysLeft, 22);
    });
    test('overspending across categories reduces shared pool', () {
      final r = calc(DateTime(2026, 12, 10), categories: [
        cat('food', 10000),
        cat('transport', 10000)
      ], transactions: [
        tx('a', 'food', 15000, DateTime(2026, 12, 9)),
        tx('b', 'transport', 7000, DateTime(2026, 12, 9))
      ]);
      expect(r.remainingAtStartOfToday, -2000);
      expect(r.status, SafeToSpendStatus.overspent);
    });
    test('upcoming bills larger than remaining pool result in overspent', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today,
          categories: [cat('food', 1000)],
          rules: [rule('bill', today, today, amount: 2000)]);
      expect(r.upcomingBills, hasLength(21));
      expect(r.dailyAllowance, -1864);
      expect(r.status, SafeToSpendStatus.overspent);
    });
    test('monthly recurrence anchored on 31st clamps to period last day', () {
      final r = calc(DateTime(2026, 4, 29), categories: [
        cat('food', 100000)
      ], rules: [
        rule('bill', DateTime(2026, 1, 31), DateTime(2026, 3, 31),
            amount: 5000, frequency: RecurrenceFrequency.monthly)
      ]);
      expect(r.upcomingBills.map((b) => b.date), [DateTime(2026, 4, 30)]);
    });
    test('paused rules and occurrences after endDate are excluded', () {
      final r = calc(DateTime(2026, 12, 10), categories: [
        cat('food', 100000)
      ], rules: [
        rule('active', DateTime(2026, 12, 1), DateTime(2026, 12, 9),
            end: DateTime(2026, 12, 12)),
        rule('paused', DateTime(2026, 12, 1), DateTime(2026, 12, 9),
            paused: true),
      ]);
      expect(r.upcomingBills.map((b) => b.date),
          [DateTime(2026, 12, 11), DateTime(2026, 12, 12)]);
    });
    test('ignores future transactions and transactions in other periods', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today, categories: [
        cat('food', 100000)
      ], transactions: [
        tx('old', 'food', 10000, DateTime(2026, 11, 30)),
        tx('future', 'food', 20000, DateTime(2026, 12, 11)),
        tx('today', 'food', 3000, today),
      ]);
      expect(r.spentBeforeToday, 0);
      expect(r.spendingToday, 3000);
    });
    test('income transactions do not change pool or spending', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today, categories: [
        cat('food', 10000)
      ], transactions: [
        tx('salary', 'income', 999999, today, type: TxType.income)
      ]);
      expect(r.spendablePool, 10000);
      expect(r.spendingToday, 0);
    });
    test('recurring income and bills in saving buckets are excluded', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today, categories: [
        cat('food', 100000),
        cat('goal', 100000)
      ], rules: [
        rule('salary', today, today, type: TxType.income),
        rule('saving', today, today, category: 'goal')
      ]);
      expect(r.upcomingBills, isEmpty);
    });
    test('tight status is below twenty percent of daily allowance', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today,
          categories: [cat('food', 22000)],
          transactions: [tx('today', 'food', 900, today)]);
      expect(r.dailyAllowance, 1000);
      expect(r.safeToSpendToday, 100);
      expect(r.status, SafeToSpendStatus.tight);
    });
    test('returns remaining values for spending buckets only', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today, categories: [
        cat('food', 10000),
        cat('transport', 5000),
        cat('fun', 5000),
        cat('goal', 90000)
      ], transactions: [
        tx('food', 'food', 2000, today),
        tx('goal', 'goal', 50000, today)
      ]);
      expect(r.buckets.map((b) => b.name), ['Needs', 'Wants']);
      expect(r.buckets.first.remainingMinorUnits, 13000);
      expect(r.buckets.last.remainingMinorUnits, 5000);
      expect(r.spendablePool, 20000);
    });
    test('does not count an already posted future occurrence twice', () {
      final today = DateTime(2026, 12, 10);
      final r = calc(today, categories: [
        cat('food', 100000)
      ], rules: [
        rule('bill', today, today, amount: 5000)
      ], transactions: [
        tx('posted', 'food', 5000, DateTime(2026, 12, 11),
            ruleId: 'bill', occurrence: DateTime(2026, 12, 11))
      ]);
      expect(r.upcomingBills, hasLength(20));
      expect(r.upcomingBills.first.date, DateTime(2026, 12, 12));
    });
  });
}
