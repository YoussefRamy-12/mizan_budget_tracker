import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/pace_calculator.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

BudgetCategory category(String id, int limit, {String? name}) =>
    BudgetCategory.minorUnits(
      id: id,
      name: name ?? id,
      iconCode: 0,
      colorValue: 0,
      monthlyLimitMinorUnits: limit,
    );

MoneyTransaction expense(
  String id,
  String categoryId,
  int amount,
  DateTime date, {
  String? ruleId,
  DateTime? occurrenceDate,
}) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: id,
      categoryId: categoryId,
      amountMinorUnits: amount,
      type: TxType.expense,
      date: date,
      recurringRuleId: ruleId,
      occurrenceDate: occurrenceDate,
    );

MoneyTransaction income(String id, int amount, DateTime date) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: id,
      categoryId: 'income',
      amountMinorUnits: amount,
      type: TxType.income,
      date: date,
    );

RecurringRule recurringRule(
  String id, {
  required DateTime start,
  required DateTime lastPosted,
  required int amount,
  String categoryId = 'food',
  TxType type = TxType.expense,
  bool paused = false,
  DateTime? end,
  RecurrenceFrequency frequency = RecurrenceFrequency.daily,
}) =>
    RecurringRule(
      id: id,
      type: type,
      amountMinorUnits: amount,
      categoryId: categoryId,
      title: id,
      frequency: frequency,
      startDate: start,
      lastPostedDate: lastPosted,
      isPaused: paused,
      endDate: end,
    );

Map<String, dynamic> planFor(
  List<String> spendingIds, {
  List<String> savingIds = const [],
}) =>
    {
      'buckets': [
        {
          'id': 'spending',
          'name': 'Needs',
          'type': 'spending',
          'categoryIds': spendingIds,
        },
        if (savingIds.isNotEmpty)
          {
            'id': 'savings',
            'name': 'Savings',
            'type': 'saving',
            'categoryIds': savingIds,
          },
      ],
    };

PaceResult calculate(
  DateTime today, {
  List<BudgetCategory> categories = const [],
  List<MoneyTransaction> transactions = const [],
  List<RecurringRule> rules = const [],
  Map<String, dynamic>? plan,
  bool safeOverspent = false,
}) =>
    PaceCalculator(clock: () => today).calculate(
      categories: categories,
      transactions: transactions,
      recurringRules: rules,
      plan: plan ?? planFor(categories.map((category) => category.id).toList()),
      safeToSpendOverspent: safeOverspent,
    );

void main() {
  group('PaceCalculator period and category arithmetic', () {
    test('uses elapsed days including today on the first and last day', () {
      final first = calculate(
        DateTime(2026, 12, 1),
        categories: [category('food', 31000)],
      ).categories.single;
      final last = calculate(
        DateTime(2026, 12, 31),
        categories: [category('food', 31000)],
      ).categories.single;

      expect(first.expectedFlexibleSpentMinorUnits, 1000);
      expect(last.expectedFlexibleSpentMinorUnits, 31000);
    });

    test('handles 28, 29, 30 and 31 day months with integer math', () {
      final months = [
        DateTime(2025, 2),
        DateTime(2024, 2),
        DateTime(2026, 4),
        DateTime(2026, 1),
      ];
      final expectedDays = [28, 29, 30, 31];

      for (var index = 0; index < months.length; index++) {
        final month = months[index];
        final result = calculate(
          month,
          categories: [category('food', 10000)],
        );
        expect(result.totalDays, expectedDays[index]);
        expect(result.elapsedDays, 1);
        expect(
          result.categories.single.expectedFlexibleSpentMinorUnits,
          10000 ~/ expectedDays[index],
        );
      }
    });

    test('separates fixed recurring bills from flexible spending', () {
      final today = DateTime(2026, 12, 10);
      final result = calculate(
        today,
        categories: [category('food', 10000)],
        rules: [
          recurringRule(
            'subscription',
            start: DateTime(2026, 12, 1),
            lastPosted: today,
            amount: 100,
            end: DateTime(2026, 12, 31),
          ),
        ],
        transactions: [
          expense(
            'posted-subscription',
            'food',
            100,
            today,
            ruleId: 'subscription',
            occurrenceDate: today,
          ),
          expense('groceries', 'food', 2000, today),
        ],
      );
      final food = result.categories.single;

      expect(food.fixedBudgetMinorUnits, 3100);
      expect(food.fixedSpentMinorUnits, 100);
      expect(food.flexibleLimitMinorUnits, 6900);
      expect(food.flexibleSpentMinorUnits, 2000);
      expect(food.expectedFlexibleSpentMinorUnits, 2225);
      expect(food.status, PaceStatus.onTrack);
    });

    test('caps flexible limit at zero when fixed bills exceed the limit', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 1000)],
        rules: [
          recurringRule(
            'large-fixed-cost',
            start: DateTime(2026, 12, 1),
            lastPosted: DateTime(2026, 12, 10),
            amount: 500,
            end: DateTime(2026, 12, 3),
          ),
        ],
        transactions: [
          expense(
            'posted-fixed',
            'food',
            500,
            DateTime(2026, 12, 1),
            ruleId: 'large-fixed-cost',
            occurrenceDate: DateTime(2026, 12, 1),
          ),
          expense('flexible', 'food', 100, DateTime(2026, 12, 10)),
        ],
      );
      final food = result.categories.single;

      expect(food.fixedBudgetMinorUnits, 1500);
      expect(food.flexibleLimitMinorUnits, 0);
      expect(food.expectedFlexibleSpentMinorUnits, 0);
      expect(food.flexibleSpentMinorUnits, 100);
      expect(food.status, PaceStatus.onTrack);
    });

    test(
        'zero flexible limit is exceeded only when total spending exceeds limit',
        () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 1000)],
        rules: [
          recurringRule(
            'fixed-costs',
            start: DateTime(2026, 12, 1),
            lastPosted: DateTime(2026, 12, 10),
            amount: 500,
            end: DateTime(2026, 12, 3),
          ),
        ],
        transactions: [
          expense(
            'fixed-posted',
            'food',
            500,
            DateTime(2026, 12, 1),
            ruleId: 'fixed-costs',
            occurrenceDate: DateTime(2026, 12, 1),
          ),
          expense('extra', 'food', 600, DateTime(2026, 12, 10)),
        ],
      ).categories.single;

      expect(result.flexibleLimitMinorUnits, 0);
      expect(result.flexibleSpentMinorUnits, 600);
      expect(result.spentMinorUnits, 1100);
      expect(result.status, PaceStatus.exceeded);
    });

    test('paused rules keep progressed occurrences but add no paused dates',
        () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 10000)],
        rules: [
          recurringRule(
            'paused',
            start: DateTime(2026, 12, 1),
            lastPosted: DateTime(2026, 12, 3),
            amount: 100,
            paused: true,
          ),
          recurringRule(
            'ended',
            start: DateTime(2026, 12, 1),
            lastPosted: DateTime(2026, 12, 5),
            amount: 200,
            end: DateTime(2026, 12, 5),
          ),
        ],
      );

      expect(result.categories.single.fixedBudgetMinorUnits, 1300);
    });

    test('ignores recurring income rules and income transactions', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 10000)],
        rules: [
          recurringRule(
            'salary',
            start: DateTime(2026, 12, 1),
            lastPosted: DateTime(2026, 12, 10),
            amount: 5000,
            type: TxType.income,
          ),
        ],
        transactions: [
          income('salary-payment', 250000, DateTime(2026, 12, 10))
        ],
      );

      expect(result.categories.single.fixedBudgetMinorUnits, 0);
      expect(result.categories.single.spentMinorUnits, 0);
      expect(result.categories.single.status, PaceStatus.onTrack);
    });

    test('ignores deleted category IDs and their transactions', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 10000)],
        plan: planFor(['food', 'deleted-category']),
        transactions: [
          expense('valid', 'food', 100, DateTime(2026, 12, 10)),
          expense('orphan', 'deleted-category', 9000, DateTime(2026, 12, 10)),
        ],
      );

      expect(result.categories, hasLength(1));
      expect(result.categories.single.categoryId, 'food');
      expect(result.categories.single.spentMinorUnits, 100);
    });

    test('a category without a positive limit has no pace status', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 0)],
        transactions: [
          expense('unbudgeted', 'food', 1000, DateTime(2026, 12, 10)),
        ],
      );

      expect(result.categories.single.status, isNull);
      expect(result.planHealth.status, PlanHealthStatus.healthy);
    });

    test('zero spending remains on track and expected pace is floored', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 10001)],
      ).categories.single;

      expect(result.spentMinorUnits, 0);
      expect(result.expectedFlexibleSpentMinorUnits, 3226);
      expect(result.status, PaceStatus.onTrack);
    });

    test('spending exactly at expected flexible pace is on track', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 31000)],
        transactions: [
          expense('expected', 'food', 10000, DateTime(2026, 12, 10)),
        ],
      ).categories.single;

      expect(result.expectedFlexibleSpentMinorUnits, 10000);
      expect(result.status, PaceStatus.onTrack);
    });

    test('120 percent is watch and the first piastre above is over pace', () {
      final categories = [category('food', 31000)];
      final atBoundary = calculate(
        DateTime(2026, 12, 10),
        categories: categories,
        transactions: [
          expense('boundary', 'food', 12000, DateTime(2026, 12, 10)),
        ],
      ).categories.single;
      final aboveBoundary = calculate(
        DateTime(2026, 12, 10),
        categories: categories,
        transactions: [
          expense('above', 'food', 12001, DateTime(2026, 12, 10)),
        ],
      ).categories.single;

      expect(atBoundary.expectedFlexibleSpentMinorUnits, 10000);
      expect(atBoundary.status, PaceStatus.watch);
      expect(aboveBoundary.status, PaceStatus.overPace);
    });

    test('early-period damping caps over pace at watch for days one to three',
        () {
      final result = calculate(
        DateTime(2026, 12, 2),
        categories: [category('food', 31000)],
        transactions: [
          expense('early-purchase', 'food', 3000, DateTime(2026, 12, 2)),
        ],
      ).categories.single;

      expect(result.expectedFlexibleSpentMinorUnits, 2000);
      expect(result.status, PaceStatus.watch);
    });

    test('total spending above the limit is exceeded, even during damping', () {
      final result = calculate(
        DateTime(2026, 12, 2),
        categories: [category('food', 1000)],
        transactions: [
          expense('over-limit', 'food', 1001, DateTime(2026, 12, 2)),
        ],
      ).categories.single;

      expect(result.status, PaceStatus.exceeded);
    });
  });

  group('PaceCalculator buckets and plan health', () {
    test('aggregates spending pace at the bucket level', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [
          category('food', 31000),
          category('transport', 31000),
        ],
        plan: planFor(['food', 'transport']),
        transactions: [
          expense('food-spend', 'food', 6000, DateTime(2026, 12, 10)),
          expense('transport-spend', 'transport', 6000, DateTime(2026, 12, 10)),
        ],
      );
      final bucket = result.buckets.single;

      expect(bucket.limitMinorUnits, 62000);
      expect(bucket.spentMinorUnits, 12000);
      expect(bucket.expectedFlexibleSpentMinorUnits, 20000);
      expect(bucket.status, PaceStatus.onTrack);
    });

    test('savings buckets report contribution progress instead of pace', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [
          category('food', 31000),
          category('goal', 5000),
        ],
        plan: planFor(['food'], savingIds: ['goal']),
        transactions: [
          expense('contribution', 'goal', 1200, DateTime(2026, 12, 10)),
        ],
      );
      final savings = result.buckets.singleWhere((bucket) => bucket.isSavings);

      expect(savings.contributionTargetMinorUnits, 5000);
      expect(savings.contributedMinorUnits, 1200);
      expect(savings.contributionProgress, closeTo(0.24, 0.0001));
      expect(savings.status, isNull);
      expect(result.categories.map((item) => item.categoryId), ['food']);
    });

    test('healthy plan has no drivers', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 31000)],
      );

      expect(result.planHealth.status, PlanHealthStatus.healthy);
      expect(result.planHealth.drivers, isEmpty);
    });

    test('watch pace makes plan health attention', () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 31000)],
        transactions: [
          expense('watch', 'food', 12000, DateTime(2026, 12, 10)),
        ],
      );

      expect(result.planHealth.status, PlanHealthStatus.attention);
      expect(result.planHealth.drivers.single.name, 'food');
    });

    test('exceeded categories make plan off track and drivers sort worst first',
        () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [
          category('food', 31000, name: 'Food'),
          category('transport', 31000, name: 'Transport'),
          category('shopping', 31000, name: 'Shopping'),
        ],
        plan: planFor(['food', 'transport', 'shopping']),
        transactions: [
          expense('food-watch', 'food', 12000, DateTime(2026, 12, 10)),
          expense('transport-over', 'transport', 32000, DateTime(2026, 12, 10)),
          expense('shopping-over', 'shopping', 33000, DateTime(2026, 12, 10)),
        ],
      );

      expect(result.planHealth.status, PlanHealthStatus.offTrack);
      expect(
        result.planHealth.drivers.map((item) => item.name),
        ['Shopping', 'Transport', 'Food'],
      );
    });

    test(
        'safe-to-spend overspend makes plan off track without category overpace',
        () {
      final result = calculate(
        DateTime(2026, 12, 10),
        categories: [category('food', 31000)],
        safeOverspent: true,
      );

      expect(result.categories.single.status, PaceStatus.onTrack);
      expect(result.planHealth.status, PlanHealthStatus.offTrack);
      expect(result.planHealth.drivers.single.categoryId, 'food');
    });
  });
}
