import 'package:flutter/foundation.dart';

import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';
import '../../../recurring/domain/repositories/recurring_repository.dart';
import '../../../recurring/domain/services/recurrence_engine.dart';

class RecurringRepositoryImpl implements RecurringRepository {
  RecurringRepositoryImpl(
    this._storage, {
    RecurrenceEngine engine = const RecurrenceEngine(),
    DateTime Function()? clock,
  })  : _engine = engine,
        _clock = clock ?? DateTime.now;

  final BudgetStorageDataSource _storage;
  final RecurrenceEngine _engine;
  final DateTime Function() _clock;

  @override
  Future<List<RecurringRule>> getRules() async =>
      (await _storage.loadState()).recurringRules;

  @override
  Future<void> saveRule(RecurringRule rule) async {
    final state = await _storage.loadState();
    final exists = state.recurringRules.any((item) => item.id == rule.id);
    final now = dateOnly(_clock());
    final safeRule = exists
        ? rule.copyWith(
            lastPostedDate: _later(
              rule.lastPostedDate,
              now.subtract(const Duration(days: 1)),
            ),
          )
        : rule;
    final rules = [
      for (final item in state.recurringRules)
        if (item.id != safeRule.id) item,
      safeRule,
    ];
    await _storage.saveState(state.copyWith(recurringRules: rules));
  }

  @override
  Future<void> setPaused(
    String id,
    bool paused, {
    required DateTime today,
  }) async {
    final state = await _storage.loadState();
    final todayOnly = dateOnly(today);
    final rules = state.recurringRules.map((rule) {
      if (rule.id != id) return rule;
      return rule.copyWith(
        isPaused: paused,
        lastPostedDate: paused
            ? rule.lastPostedDate
            : _later(
                rule.lastPostedDate,
                todayOnly.subtract(const Duration(days: 1)),
              ),
      );
    }).toList();
    await _storage.saveState(state.copyWith(recurringRules: rules));
  }

  @override
  Future<void> deleteRule(
    String id, {
    bool deletePostedTransactions = false,
  }) async {
    final state = await _storage.loadState();
    await _storage.saveState(state.copyWith(
      recurringRules:
          state.recurringRules.where((rule) => rule.id != id).toList(),
      transactions: deletePostedTransactions
          ? state.transactions
              .where((transaction) => transaction.recurringRuleId != id)
              .toList()
          : state.transactions,
    ));
  }

  @override
  Future<void> processDue({required DateTime today}) async {
    final state = await _storage.loadState();
    if (state.recurringRules.isEmpty) return;

    final transactions = [...state.transactions];
    final transactionIds = transactions.map((item) => item.id).toSet();
    var changed = false;
    final updatedRules = <RecurringRule>[];

    for (final rule in state.recurringRules) {
      if (rule.isPaused) {
        updatedRules.add(rule);
        continue;
      }

      final batch = _engine.dueOccurrences(rule: rule, today: today);
      for (final occurrence in batch.occurrences) {
        final key = 'recurring_${rule.id}_${dateOnlyKey(occurrence)}';
        if (transactionIds.add(key)) {
          transactions.insert(
            0,
            MoneyTransaction.minorUnits(
              id: key,
              title: rule.title,
              categoryId: rule.categoryId,
              amountMinorUnits: rule.amountMinorUnits,
              type: rule.type,
              date: dateOnly(occurrence),
              note: rule.note,
              recurringRuleId: rule.id,
              occurrenceDate: dateOnly(occurrence),
            ),
          );
          changed = true;
        }
      }

      final updated = rule.copyWith(lastPostedDate: batch.progressDate);
      if (updated.lastPostedDate != rule.lastPostedDate) changed = true;
      updatedRules.add(updated);
      if (batch.capReached) {
        debugPrint(
          'Recurring catch-up cap reached for rule ${rule.id}; remaining '
          'occurrences will be processed on the next app open.',
        );
      }
    }

    if (changed) {
      await _storage.saveState(
        state.copyWith(
          transactions: transactions,
          recurringRules: updatedRules,
        ),
      );
    }
  }

  DateTime _later(DateTime a, DateTime b) =>
      dateOnly(a).isAfter(dateOnly(b)) ? dateOnly(a) : dateOnly(b);
}
