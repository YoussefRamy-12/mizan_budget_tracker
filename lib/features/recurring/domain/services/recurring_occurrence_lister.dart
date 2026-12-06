import '../entities/recurring_rule.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import 'recurrence_engine.dart';

/// Lists expense occurrences for a calendar-date range. Posted transaction
/// metadata is authoritative for an occurrence's amount and category;
/// lastPostedDate remains the progress cursor if its transaction was removed.
class RecurringOccurrence {
  const RecurringOccurrence({
    required this.ruleId,
    required this.title,
    required this.categoryId,
    required this.amountMinorUnits,
    required this.date,
    required this.isPosted,
  });

  final String ruleId;
  final String title;
  final String categoryId;
  final int amountMinorUnits;
  final DateTime date;
  final bool isPosted;
}

class RecurringOccurrenceLister {
  const RecurringOccurrenceLister({
    this.recurrenceEngine = const RecurrenceEngine(),
  });

  final RecurrenceEngine recurrenceEngine;

  List<RecurringOccurrence> listOccurrences({
    required List<RecurringRule> rules,
    required List<MoneyTransaction> transactions,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = dateOnly(startDate);
    final end = dateOnly(endDate);
    if (end.isBefore(start)) return const [];

    final postedTransactions = transactions.where((transaction) {
      final occurrenceDate = transaction.occurrenceDate;
      return transaction.type == TxType.expense &&
          transaction.recurringRuleId != null &&
          occurrenceDate != null &&
          !dateOnly(occurrenceDate).isBefore(start) &&
          !dateOnly(occurrenceDate).isAfter(end);
    }).toList(growable: false);

    final postedByKey = <String, MoneyTransaction>{};
    for (final transaction in postedTransactions) {
      postedByKey.putIfAbsent(
        _key(transaction.recurringRuleId!, transaction.occurrenceDate!),
        () => transaction,
      );
    }

    final result = <RecurringOccurrence>[];
    final includedKeys = <String>{};

    for (final rule in rules) {
      if (rule.type != TxType.expense) continue;

      var cursor = start.subtract(const Duration(days: 1));
      while (true) {
        final occurrence = recurrenceEngine.nextOccurrence(
          rule,
          after: cursor,
        );
        if (occurrence == null || occurrence.isAfter(end)) break;

        final key = _key(rule.id, occurrence);
        final posted = postedByKey[key];
        final alreadyProgressed =
            !occurrence.isAfter(dateOnly(rule.lastPostedDate));
        final shouldInclude =
            !rule.isPaused || posted != null || alreadyProgressed;

        if (shouldInclude) {
          result.add(
            RecurringOccurrence(
              ruleId: rule.id,
              title: posted?.title ?? rule.title,
              categoryId: posted?.categoryId ?? rule.categoryId,
              amountMinorUnits:
                  posted?.amountMinorUnits ?? rule.amountMinorUnits,
              date: occurrence,
              isPosted: posted != null || alreadyProgressed,
            ),
          );
          includedKeys.add(key);
        }
        cursor = occurrence;
      }
    }

    // Preserve real posted occurrences if a rule was edited after posting or
    // deleted. The transaction remains the source of truth for that history.
    for (final transaction in postedTransactions) {
      final ruleId = transaction.recurringRuleId!;
      final occurrenceDate = dateOnly(transaction.occurrenceDate!);
      final key = _key(ruleId, occurrenceDate);
      if (includedKeys.contains(key)) continue;
      result.add(
        RecurringOccurrence(
          ruleId: ruleId,
          title: transaction.title,
          categoryId: transaction.categoryId,
          amountMinorUnits: transaction.amountMinorUnits,
          date: occurrenceDate,
          isPosted: true,
        ),
      );
    }

    result.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byTitle = a.title.compareTo(b.title);
      return byTitle != 0 ? byTitle : a.ruleId.compareTo(b.ruleId);
    });
    return List.unmodifiable(result);
  }

  String _key(String ruleId, DateTime date) =>
      '$ruleId:${dateOnlyKey(date)}';
}
