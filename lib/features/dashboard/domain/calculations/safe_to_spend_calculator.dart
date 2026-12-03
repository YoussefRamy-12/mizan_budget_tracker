import 'package:flutter/foundation.dart';

import '../../../../core/money/money_units.dart';

import '../../../categories/domain/entities/budget_category.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';
import '../../../recurring/domain/services/recurrence_engine.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

enum SafeToSpendStatus { noBudget, onTrack, tight, overspent }

@immutable
class UpcomingSafeBill {
  const UpcomingSafeBill(
      {required this.ruleId,
      required this.title,
      required this.categoryId,
      required this.amountMinorUnits,
      required this.date});
  final String ruleId;
  final String title;
  final String categoryId;
  final int amountMinorUnits;
  final DateTime date;
}

@immutable
class SafeToSpendBucket {
  const SafeToSpendBucket(
      {required this.id,
      required this.name,
      required this.budgetMinorUnits,
      required this.spentMinorUnits,
      required this.remainingMinorUnits});
  final String id;
  final String name;
  final int budgetMinorUnits;
  final int spentMinorUnits;
  final int remainingMinorUnits;
}

@immutable
class SafeToSpendResult {
  const SafeToSpendResult(
      {required this.dailyAllowance,
      required this.safeToSpendToday,
      required this.spendingToday,
      required this.remainingAtStartOfToday,
      required this.upcomingBills,
      required this.daysLeft,
      required this.status,
      required this.spendablePool,
      required this.spentBeforeToday,
      required this.buckets});
  final int dailyAllowance;
  final int safeToSpendToday;
  final int spendingToday;
  final int remainingAtStartOfToday;
  final List<UpcomingSafeBill> upcomingBills;
  final int daysLeft;
  final SafeToSpendStatus status;
  final int spendablePool;
  final int spentBeforeToday;
  final List<SafeToSpendBucket> buckets;
  int get upcomingBillsTotal {
    final total = upcomingBills.fold<BigInt>(
      BigInt.zero,
      (sum, bill) => sum + BigInt.from(bill.amountMinorUnits),
    );
    final maximum = BigInt.from(MoneyUnits.maximumSafeMinorUnits);
    return total > maximum ? MoneyUnits.maximumSafeMinorUnits : total.toInt();
  }

  static const int tightThresholdNumerator = 20;
  static const int tightThresholdDenominator = 100;
}

class SafeToSpendCalculator {
  const SafeToSpendCalculator(
      {required this.clock, this.recurrenceEngine = const RecurrenceEngine()});
  final DateTime Function() clock;
  final RecurrenceEngine recurrenceEngine;

  SafeToSpendResult calculate(
      {required List<BudgetCategory> categories,
      required List<MoneyTransaction> transactions,
      required List<RecurringRule> recurringRules,
      required Map<String, dynamic>? plan}) {
    final today = _dateOnly(clock());
    final start = DateTime(today.year, today.month);
    final end = DateTime(today.year, today.month + 1, 0);
    final daysLeft = end.day - today.day + 1;
    final byId = {for (final category in categories) category.id: category};
    final rawBuckets = plan?['buckets'];
    final buckets = <_BucketInput>[];
    if (rawBuckets is List) {
      for (final raw in rawBuckets) {
        if (raw is! Map) continue;
        final bucket = Map<String, dynamic>.from(raw);
        if (bucket['type'] != 'spending') continue;
        final ids = (bucket['categoryIds'] as List? ?? const [])
            .whereType<String>()
            .where(byId.containsKey)
            .toSet()
            .toList();
        if (ids.isNotEmpty) {
          buckets.add(_BucketInput(
              id: bucket['id'] as String? ?? 'spending_${buckets.length}',
              name: bucket['name'] as String? ?? 'Spending',
              categoryIds: ids));
        }
      }
    }
    final spendIds = buckets.expand((bucket) => bucket.categoryIds).toSet();
    final pool = categories.where((c) => spendIds.contains(c.id)).fold<BigInt>(
        BigInt.zero, (sum, c) => sum + BigInt.from(c.monthlyLimitMinorUnits));
    final periodExpenses = transactions.where((t) =>
        t.type == TxType.expense &&
        spendIds.contains(t.categoryId) &&
        !_dateOnly(t.date).isBefore(start) &&
        !_dateOnly(t.date).isAfter(end));
    final before = periodExpenses
        .where((t) => _dateOnly(t.date).isBefore(today))
        .fold<BigInt>(
            BigInt.zero, (sum, t) => sum + BigInt.from(t.amountMinorUnits));
    final todaySpent = periodExpenses
        .where((t) => _dateOnly(t.date) == today)
        .fold<BigInt>(
            BigInt.zero, (sum, t) => sum + BigInt.from(t.amountMinorUnits));
    final remaining = pool - before;
    final bills = _bills(recurringRules, spendIds, transactions, today, end);
    final billTotal = bills.fold<BigInt>(
        BigInt.zero, (sum, bill) => sum + BigInt.from(bill.amountMinorUnits));
    final daily = _floorDivide(remaining - billTotal, daysLeft);
    final safe = daily - todaySpent;
    final bucketResults = buckets.map((bucket) {
      final ids = bucket.categoryIds.toSet();
      final budget = categories.where((c) => ids.contains(c.id)).fold<BigInt>(
          BigInt.zero, (sum, c) => sum + BigInt.from(c.monthlyLimitMinorUnits));
      final spent = periodExpenses
          .where((t) => ids.contains(t.categoryId))
          .fold<BigInt>(
              BigInt.zero, (sum, t) => sum + BigInt.from(t.amountMinorUnits));
      return SafeToSpendBucket(
          id: bucket.id,
          name: bucket.name,
          budgetMinorUnits: _toInt(budget),
          spentMinorUnits: _toInt(spent),
          remainingMinorUnits: _toInt(budget - spent));
    }).toList(growable: false);
    final status = pool <= BigInt.zero
        ? SafeToSpendStatus.noBudget
        : remaining.isNegative || daily.isNegative || safe.isNegative
            ? SafeToSpendStatus.overspent
            : safe > BigInt.zero &&
                    safe * BigInt.from(100) < daily * BigInt.from(20)
                ? SafeToSpendStatus.tight
                : SafeToSpendStatus.onTrack;
    return SafeToSpendResult(
        dailyAllowance: _toInt(daily),
        safeToSpendToday: _toInt(safe),
        spendingToday: _toInt(todaySpent),
        remainingAtStartOfToday: _toInt(remaining),
        upcomingBills: List.unmodifiable(bills),
        daysLeft: daysLeft < 1 ? 1 : daysLeft,
        status: status,
        spendablePool: _toInt(pool),
        spentBeforeToday: _toInt(before),
        buckets: List.unmodifiable(bucketResults));
  }

  List<UpcomingSafeBill> _bills(List<RecurringRule> rules, Set<String> spendIds,
      List<MoneyTransaction> transactions, DateTime today, DateTime end) {
    final posted = <String>{};
    for (final t in transactions) {
      if (t.recurringRuleId != null && t.occurrenceDate != null) {
        posted.add('${t.recurringRuleId}:${_key(t.occurrenceDate!)}');
      }
    }
    final result = <UpcomingSafeBill>[];
    for (final rule in rules) {
      if (rule.isPaused ||
          rule.type != TxType.expense ||
          !spendIds.contains(rule.categoryId)) {
        continue;
      }
      var cursor = _dateOnly(rule.lastPostedDate);
      if (cursor.isBefore(today)) cursor = today;
      while (true) {
        final occurrence = recurrenceEngine.nextOccurrence(rule, after: cursor);
        if (occurrence == null ||
            occurrence.isAfter(end) ||
            !occurrence.isAfter(today)) {
          break;
        }
        if (!posted.contains('${rule.id}:${_key(occurrence)}')) {
          result.add(UpcomingSafeBill(
              ruleId: rule.id,
              title: rule.title,
              categoryId: rule.categoryId,
              amountMinorUnits: rule.amountMinorUnits,
              date: occurrence));
        }
        cursor = occurrence;
      }
    }
    result.sort((a, b) {
      final date = a.date.compareTo(b.date);
      return date != 0 ? date : a.title.compareTo(b.title);
    });
    return result;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static BigInt _floorDivide(BigInt n, int d) {
    final divisor = BigInt.from(d);
    final q = n ~/ divisor;
    return n.isNegative && n.remainder(divisor) != BigInt.zero
        ? q - BigInt.one
        : q;
  }

  static int _toInt(BigInt n) {
    final max = BigInt.from(MoneyUnits.maximumSafeMinorUnits);
    if (n > max) return MoneyUnits.maximumSafeMinorUnits;
    if (n < -max) return -MoneyUnits.maximumSafeMinorUnits;
    return n.toInt();
  }
}

class _BucketInput {
  const _BucketInput(
      {required this.id, required this.name, required this.categoryIds});
  final String id;
  final String name;
  final List<String> categoryIds;
}
