import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/recurring/domain/services/recurrence_engine.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

RecurringRule rule({
  DateTime? start,
  DateTime? lastPosted,
  DateTime? end,
  RecurrenceFrequency frequency = RecurrenceFrequency.daily,
  int interval = 1,
  bool paused = false,
}) {
  final startDate = start ?? DateTime(2026, 1, 1);
  return RecurringRule(
    id: 'r1',
    type: TxType.expense,
    amountMinorUnits: 1250,
    categoryId: 'food',
    title: 'Coffee',
    frequency: frequency,
    interval: interval,
    startDate: startDate,
    endDate: end,
    isPaused: paused,
    lastPostedDate: lastPosted ?? startDate.subtract(const Duration(days: 1)),
  );
}

void main() {
  const engine = RecurrenceEngine();

  test('daily recurrence respects interval and date-only boundaries', () {
    final batch = engine.dueOccurrences(
      rule: rule(interval: 2),
      today: DateTime(2026, 1, 5, 23, 59),
    );
    expect(batch.occurrences, [
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 3),
      DateTime(2026, 1, 5),
    ]);
    expect(batch.progressDate, DateTime(2026, 1, 5));
  });

  test('weekly recurrence is anchored to the start weekday', () {
    final batch = engine.dueOccurrences(
      rule: rule(
        start: DateTime(2026, 1, 5),
        frequency: RecurrenceFrequency.weekly,
      ),
      today: DateTime(2026, 1, 20),
    );
    expect(batch.occurrences, [
      DateTime(2026, 1, 5),
      DateTime(2026, 1, 12),
      DateTime(2026, 1, 19),
    ]);
  });

  test('monthly 31st clamps to the last day of shorter months', () {
    final batch = engine.dueOccurrences(
      rule: rule(
        start: DateTime(2026, 1, 31),
        frequency: RecurrenceFrequency.monthly,
      ),
      today: DateTime(2026, 4, 30),
    );
    expect(batch.occurrences, [
      DateTime(2026, 1, 31),
      DateTime(2026, 2, 28),
      DateTime(2026, 3, 31),
      DateTime(2026, 4, 30),
    ]);
  });

  test('monthly 31st clamps to leap-day in leap years', () {
    final batch = engine.dueOccurrences(
      rule: rule(
        start: DateTime(2024, 1, 31),
        frequency: RecurrenceFrequency.monthly,
      ),
      today: DateTime(2024, 3, 31),
    );
    expect(batch.occurrences, [
      DateTime(2024, 1, 31),
      DateTime(2024, 2, 29),
      DateTime(2024, 3, 31),
    ]);
  });

  test('yearly leap-day anchor clamps in non-leap years and restores leap day',
      () {
    final batch = engine.dueOccurrences(
      rule: rule(
        start: DateTime(2024, 2, 29),
        frequency: RecurrenceFrequency.yearly,
      ),
      today: DateTime(2028, 2, 29),
    );
    expect(batch.occurrences, [
      DateTime(2024, 2, 29),
      DateTime(2025, 2, 28),
      DateTime(2026, 2, 28),
      DateTime(2027, 2, 28),
      DateTime(2028, 2, 29),
    ]);
  });

  test('catch-up handles long gaps but caps one run', () {
    const capped = RecurrenceEngine(maxOccurrencesPerRule: 366);
    final batch = capped.dueOccurrences(
      rule: rule(start: DateTime(2020, 1, 1)),
      today: DateTime(2026, 1, 1),
    );
    expect(batch.occurrences, hasLength(366));
    expect(batch.capReached, isTrue);
    expect(batch.progressDate, batch.occurrences.last);
  });

  test('startDate and endDate are inclusive boundaries', () {
    final batch = engine.dueOccurrences(
      rule: rule(
        start: DateTime(2026, 1, 3),
        lastPosted: DateTime(2026, 1, 1),
        end: DateTime(2026, 1, 5),
      ),
      today: DateTime(2026, 1, 8),
    );
    expect(batch.occurrences, [
      DateTime(2026, 1, 3),
      DateTime(2026, 1, 4),
      DateTime(2026, 1, 5),
    ]);
    expect(batch.nextDueDate, isNull);
  });

  test('future start date does not post early', () {
    final batch = engine.dueOccurrences(
      rule: rule(start: DateTime(2026, 2, 1)),
      today: DateTime(2026, 1, 31),
    );
    expect(batch.occurrences, isEmpty);
    expect(batch.progressDate, DateTime(2026, 1, 31));
  });

  test('paused rules are skipped without advancing progress', () {
    final paused = rule(paused: true);
    final batch = engine.dueOccurrences(
      rule: paused,
      today: DateTime(2026, 1, 10),
    );
    expect(batch.occurrences, isEmpty);
    expect(batch.progressDate, paused.lastPostedDate);
  });

  test('resumed rules start at today when progress is reset to yesterday', () {
    final resumed = rule(
      start: DateTime(2026, 1, 1),
      lastPosted: DateTime(2026, 1, 9),
    );
    final batch = engine.dueOccurrences(
      rule: resumed,
      today: DateTime(2026, 1, 10),
    );
    expect(batch.occurrences, [DateTime(2026, 1, 10)]);
  });
}
