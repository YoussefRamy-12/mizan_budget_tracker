import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/domain/services/goal_calculator.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

Goal goal({
  int target = 10000,
  DateTime? createdAt,
  DateTime? targetDate,
  bool archived = false,
}) =>
    Goal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: target,
      categoryId: 'savings',
      createdAt: createdAt ?? DateTime(2026, 1, 1),
      targetDate: targetDate,
      isArchived: archived,
    );

MoneyTransaction contribution(String id, int amount, DateTime date) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: 'Saving',
      categoryId: 'savings',
      amountMinorUnits: amount,
      type: TxType.expense,
      date: date,
      goalId: 'g1',
    );

void main() {
  test('calculates raw saved, remaining and clamped progress', () {
    final result = GoalCalculator.calculate(
      goal: goal(),
      transactions: [
        contribution('a', 7000, DateTime(2026, 1, 10)),
        contribution('b', 6000, DateTime(2026, 2, 10)),
      ],
      now: DateTime(2026, 2, 15),
      resolvedCategoryId: 'savings',
    );
    expect(result.savedPiastres, 13000);
    expect(result.contributedThisMonth, 6000);
    expect(result.remainingPiastres, 0);
    expect(result.progressFraction, 1);
    expect(result.isCompleted, isTrue);
    expect(result.status, GoalStatus.completed);
  });

  test('target date in current month counts current month inclusively', () {
    final result = GoalCalculator.calculate(
      goal: goal(
        createdAt: DateTime(2026, 12, 1),
        targetDate: DateTime(2026, 12, 31),
      ),
      transactions: [],
      now: DateTime(2026, 12, 7),
      resolvedCategoryId: 'savings',
    );
    expect(result.monthsLeft, 1);
    expect(result.suggestedMonthlyPiastres, 10000);
    expect(result.contributedThisMonth, 0);
    expect(result.status, GoalStatus.behind);
  });

  test('month calculation handles end-of-month and leap-year targets', () {
    final february2027 = GoalCalculator.calculate(
      goal: goal(
        createdAt: DateTime(2027, 1, 31),
        targetDate: DateTime(2027, 2, 28),
      ),
      transactions: [],
      now: DateTime(2027, 1, 31),
    );
    expect(february2027.monthsLeft, 2);

    final leapFebruary = GoalCalculator.calculate(
      goal: goal(
        createdAt: DateTime(2028, 1, 31),
        targetDate: DateTime(2028, 2, 29),
      ),
      transactions: [],
      now: DateTime(2028, 1, 31),
    );
    expect(leapFebruary.monthsLeft, 2);
  });

  test('uses linear expectation or current-month contribution for on-track',
      () {
    final target = goal(
      target: 5900,
      createdAt: DateTime(2026, 1, 1),
      targetDate: DateTime(2026, 2, 28),
    );
    final linear = GoalCalculator.calculate(
      goal: target,
      transactions: [contribution('a', 1600, DateTime(2026, 1, 15))],
      now: DateTime(2026, 1, 15),
    );
    expect(linear.status, GoalStatus.onTrack);

    final monthly = GoalCalculator.calculate(
      goal: target,
      transactions: [contribution('b', 3000, DateTime(2026, 1, 15))],
      now: DateTime(2026, 1, 15),
    );
    expect(monthly.status, GoalStatus.onTrack);
  });

  test('suggested monthly amount rounds up using integer piastres', () {
    final result = GoalCalculator.calculate(
      goal: goal(
        target: 10001,
        createdAt: DateTime(2026, 1, 1),
        targetDate: DateTime(2026, 2, 28),
      ),
      transactions: [],
      now: DateTime(2026, 1, 1),
    );
    expect(result.monthsLeft, 2);
    expect(result.suggestedMonthlyPiastres, 5001);
  });

  test('lowering target below saved amount marks the goal completed', () {
    final existing = goal(target: 20000);
    final lowered = existing.copyWith(targetPiastres: 10000);
    final result = GoalCalculator.calculate(
      goal: lowered,
      transactions: [contribution('saved', 15000, DateTime(2026, 1, 10))],
      now: DateTime(2026, 1, 15),
    );
    expect(result.savedPiastres, 15000);
    expect(result.remainingPiastres, 0);
    expect(result.isCompleted, isTrue);
    expect(result.status, GoalStatus.completed);
  });

  test('returns overdue only when date passed and goal incomplete', () {
    final result = GoalCalculator.calculate(
      goal: goal(targetDate: DateTime(2026, 2, 1)),
      transactions: [],
      now: DateTime(2026, 2, 2),
    );
    expect(result.status, GoalStatus.overdue);
  });

  test('no-date goals and zero contributions are handled', () {
    final result = GoalCalculator.calculate(
      goal: goal(),
      transactions: [],
      now: DateTime(2026, 2, 2),
      resolvedCategoryId: null,
    );
    expect(result.savedPiastres, 0);
    expect(result.remainingPiastres, 10000);
    expect(result.progressFraction, 0);
    expect(result.status, GoalStatus.noDate);
    expect(result.canReceiveContributions, isFalse);
  });

  test('rejects target date before creation date', () {
    expect(
      () => goal(
        createdAt: DateTime(2026, 2, 2),
        targetDate: DateTime(2026, 2, 1),
      ).validate(),
      throwsFormatException,
    );
  });

  test('archived goal remains calculable but is marked archived', () {
    final archived = goal(archived: true);
    expect(archived.isArchived, isTrue);
    final result = GoalCalculator.calculate(
      goal: archived,
      transactions: [],
      now: DateTime(2026, 1, 1),
    );
    expect(result.goal.isArchived, isTrue);
  });
}
