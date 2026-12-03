import '../entities/recurring_rule.dart';

class RecurrenceBatch {
  const RecurrenceBatch({
    required this.occurrences,
    required this.nextDueDate,
    required this.capReached,
    required this.progressDate,
  });

  final List<DateTime> occurrences;
  final DateTime? nextDueDate;
  final bool capReached;
  final DateTime progressDate;
}

/// Pure recurrence calculations. Dates are treated as local calendar dates,
/// never as instants; inject [today] to make catch-up deterministic in tests.
class RecurrenceEngine {
  const RecurrenceEngine({this.maxOccurrencesPerRule = 366});

  final int maxOccurrencesPerRule;

  RecurrenceBatch dueOccurrences({
    required RecurringRule rule,
    required DateTime today,
  }) {
    final normalizedToday = dateOnly(today);
    if (rule.isPaused || normalizedToday.isBefore(dateOnly(rule.startDate))) {
      return RecurrenceBatch(
        occurrences: const [],
        nextDueDate: nextOccurrence(rule, after: normalizedToday),
        capReached: false,
        progressDate: dateOnly(rule.lastPostedDate),
      );
    }

    final cursor = dateOnly(rule.lastPostedDate);
    var index = _firstIndexAfter(rule, cursor);
    final due = <DateTime>[];
    while (due.length < maxOccurrencesPerRule) {
      final occurrence = _occurrenceAt(rule, index);
      if (occurrence.isAfter(normalizedToday) ||
          (rule.endDate != null &&
              occurrence.isAfter(dateOnly(rule.endDate!)))) {
        break;
      }
      if (!occurrence.isBefore(dateOnly(rule.startDate))) {
        due.add(occurrence);
      }
      index++;
    }

    final next = _occurrenceAt(rule, index);
    final capReached = due.length == maxOccurrencesPerRule &&
        !next.isAfter(normalizedToday) &&
        (rule.endDate == null || !next.isAfter(dateOnly(rule.endDate!)));
    final progress = capReached
        ? due.last
        : normalizedToday.isBefore(dateOnly(rule.startDate))
            ? dateOnly(rule.lastPostedDate)
            : normalizedToday;

    return RecurrenceBatch(
      occurrences: List.unmodifiable(due),
      nextDueDate: rule.endDate != null && next.isAfter(dateOnly(rule.endDate!))
          ? null
          : next,
      capReached: capReached,
      progressDate: progress,
    );
  }

  DateTime? nextOccurrence(RecurringRule rule, {required DateTime after}) {
    var index = _firstIndexAfter(rule, dateOnly(after));
    final candidate = _occurrenceAt(rule, index);
    if (rule.endDate != null && candidate.isAfter(dateOnly(rule.endDate!))) {
      return null;
    }
    return candidate.isBefore(dateOnly(rule.startDate))
        ? dateOnly(rule.startDate)
        : candidate;
  }

  int _firstIndexAfter(RecurringRule rule, DateTime cursor) {
    final start = dateOnly(rule.startDate);
    if (cursor.isBefore(start)) return 0;
    final interval = rule.interval;
    int estimate;
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        estimate = _calendarDaysBetween(start, cursor) ~/ interval;
        break;
      case RecurrenceFrequency.weekly:
        estimate = _calendarDaysBetween(start, cursor) ~/ (7 * interval);
        break;
      case RecurrenceFrequency.monthly:
        final months =
            (cursor.year - start.year) * 12 + cursor.month - start.month;
        estimate = months ~/ interval;
        break;
      case RecurrenceFrequency.yearly:
        estimate = (cursor.year - start.year) ~/ interval;
        break;
    }
    while (!_occurrenceAt(rule, estimate).isAfter(cursor)) {
      estimate++;
    }
    while (estimate > 0 && _occurrenceAt(rule, estimate - 1).isAfter(cursor)) {
      estimate--;
    }
    return estimate;
  }

  DateTime _occurrenceAt(RecurringRule rule, int index) {
    final start = dateOnly(rule.startDate);
    final step = index * rule.interval;
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        return _calendarAddDays(start, step);
      case RecurrenceFrequency.weekly:
        return _calendarAddDays(start, 7 * step);
      case RecurrenceFrequency.monthly:
        final monthIndex = start.year * 12 + start.month - 1 + step;
        final year = monthIndex ~/ 12;
        final month = monthIndex % 12 + 1;
        final lastDay = DateTime(year, month + 1, 0).day;
        return DateTime(year, month, start.day.clamp(1, lastDay).toInt());
      case RecurrenceFrequency.yearly:
        final year = start.year + step;
        final lastDay = DateTime(year, start.month + 1, 0).day;
        return DateTime(year, start.month, start.day.clamp(1, lastDay).toInt());
    }
  }
}

int _calendarDaysBetween(DateTime start, DateTime end) =>
    DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;

DateTime _calendarAddDays(DateTime start, int days) =>
    DateTime(start.year, start.month, start.day + days);
