import '../../../../core/money/money_units.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';
import '../../../recurring/domain/services/recurrence_engine.dart';
import '../../../recurring/domain/services/recurring_occurrence_lister.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

enum PaceStatus { onTrack, watch, overPace, exceeded }

enum PlanHealthStatus { healthy, attention, offTrack }

class PaceCategoryResult {
  const PaceCategoryResult({
    required this.categoryId,
    required this.name,
    required this.limitMinorUnits,
    required this.spentMinorUnits,
    required this.fixedBudgetMinorUnits,
    required this.fixedSpentMinorUnits,
    required this.flexibleLimitMinorUnits,
    required this.flexibleSpentMinorUnits,
    required this.expectedFlexibleSpentMinorUnits,
    required this.expectedTotalSpentByNowMinorUnits,
    required this.status,
  });

  final String categoryId;
  final String name;
  final int limitMinorUnits;
  final int spentMinorUnits;
  final int fixedBudgetMinorUnits;
  final int fixedSpentMinorUnits;
  final int flexibleLimitMinorUnits;
  final int flexibleSpentMinorUnits;
  final int expectedFlexibleSpentMinorUnits;
  final int expectedTotalSpentByNowMinorUnits;

  /// Null means the category has no positive monthly limit.
  final PaceStatus? status;

  int get aheadOfPaceMinorUnits => _positiveDifference(
      flexibleSpentMinorUnits, expectedFlexibleSpentMinorUnits);

  int get overLimitMinorUnits =>
      _positiveDifference(spentMinorUnits, limitMinorUnits);
}

class PaceBucketResult {
  const PaceBucketResult({
    required this.id,
    required this.name,
    required this.isSavings,
    required this.limitMinorUnits,
    required this.spentMinorUnits,
    required this.fixedBudgetMinorUnits,
    required this.fixedSpentMinorUnits,
    required this.flexibleLimitMinorUnits,
    required this.flexibleSpentMinorUnits,
    required this.expectedFlexibleSpentMinorUnits,
    required this.expectedTotalSpentByNowMinorUnits,
    required this.status,
    required this.contributedMinorUnits,
    required this.contributionTargetMinorUnits,
    required this.contributionProgress,
  });

  final String id;
  final String name;
  final bool isSavings;
  final int limitMinorUnits;
  final int spentMinorUnits;
  final int fixedBudgetMinorUnits;
  final int fixedSpentMinorUnits;
  final int flexibleLimitMinorUnits;
  final int flexibleSpentMinorUnits;
  final int expectedFlexibleSpentMinorUnits;
  final int expectedTotalSpentByNowMinorUnits;
  final PaceStatus? status;
  final int contributedMinorUnits;
  final int contributionTargetMinorUnits;
  final double? contributionProgress;

  int get aheadOfPaceMinorUnits => _positiveDifference(
      flexibleSpentMinorUnits, expectedFlexibleSpentMinorUnits);

  int get overLimitMinorUnits =>
      _positiveDifference(spentMinorUnits, limitMinorUnits);
}

class PlanHealthResult {
  PlanHealthResult({
    required this.status,
    required List<PaceCategoryResult> drivers,
    required this.safeToSpendOverspent,
  }) : drivers = List.unmodifiable(drivers);

  final PlanHealthStatus status;
  final List<PaceCategoryResult> drivers;
  final bool safeToSpendOverspent;
}

class PaceResult {
  PaceResult({
    required this.periodStart,
    required this.periodEnd,
    required this.elapsedDays,
    required this.totalDays,
    required List<PaceCategoryResult> categories,
    required List<PaceBucketResult> buckets,
    required this.planHealth,
  })  : categories = List.unmodifiable(categories),
        buckets = List.unmodifiable(buckets),
        categoriesById = Map.unmodifiable({
          for (final category in categories) category.categoryId: category,
        });

  final DateTime periodStart;
  final DateTime periodEnd;
  final int elapsedDays;
  final int totalDays;
  final List<PaceCategoryResult> categories;
  final List<PaceBucketResult> buckets;
  final Map<String, PaceCategoryResult> categoriesById;
  final PlanHealthResult planHealth;
}

/// Pure calendar-month pace and plan-health calculations. Monetary arithmetic
/// uses integer piastres and the injected clock makes dates deterministic.
class PaceCalculator {
  const PaceCalculator({
    required this.clock,
    this.recurrenceEngine = const RecurrenceEngine(),
  });

  static const int watchThresholdNumerator = 120;
  static const int watchThresholdDenominator = 100;
  static const int earlyPeriodDampingDays = 3;

  final DateTime Function() clock;
  final RecurrenceEngine recurrenceEngine;

  PaceResult calculate({
    required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions,
    required List<RecurringRule> recurringRules,
    required Map<String, dynamic>? plan,
    bool safeToSpendOverspent = false,
  }) {
    final today = _dateOnly(clock());
    final periodStart = DateTime(today.year, today.month);
    final periodEnd = DateTime(today.year, today.month + 1, 0);
    final totalDays = periodEnd.day;
    final elapsedDays = today.day;
    final categoryById = {
      for (final category in categories) category.id: category,
    };
    final bucketInputs = _readBuckets(plan, categoryById);
    final spendingCategoryIds = bucketInputs
        .where((bucket) => !bucket.isSavings)
        .expand((bucket) => bucket.categoryIds)
        .toSet();
    final allPlannedCategoryIds =
        bucketInputs.expand((bucket) => bucket.categoryIds).toSet();

    final periodExpenses = transactions.where((transaction) {
      final date = _dateOnly(transaction.date);
      return transaction.type == TxType.expense &&
          allPlannedCategoryIds.contains(transaction.categoryId) &&
          !date.isBefore(periodStart) &&
          !date.isAfter(periodEnd);
    }).toList(growable: false);

    final spentByCategory = <String, BigInt>{};
    final fixedSpentByCategory = <String, BigInt>{};
    for (final transaction in periodExpenses) {
      final amount = BigInt.from(transaction.amountMinorUnits);
      spentByCategory.update(
        transaction.categoryId,
        (value) => value + amount,
        ifAbsent: () => amount,
      );
      if (transaction.recurringRuleId != null) {
        fixedSpentByCategory.update(
          transaction.categoryId,
          (value) => value + amount,
          ifAbsent: () => amount,
        );
      }
    }

    final occurrences = RecurringOccurrenceLister(
      recurrenceEngine: recurrenceEngine,
    ).listOccurrences(
      rules: recurringRules,
      transactions: transactions,
      startDate: periodStart,
      endDate: periodEnd,
    );
    final fixedBudgetByCategory = <String, BigInt>{};
    for (final occurrence in occurrences) {
      if (!allPlannedCategoryIds.contains(occurrence.categoryId)) continue;
      final amount = BigInt.from(occurrence.amountMinorUnits);
      fixedBudgetByCategory.update(
        occurrence.categoryId,
        (value) => value + amount,
        ifAbsent: () => amount,
      );
    }

    final categoryResults = <PaceCategoryResult>[];
    for (final category in categories) {
      if (!spendingCategoryIds.contains(category.id)) continue;
      final limit = BigInt.from(category.monthlyLimitMinorUnits);
      final spent = spentByCategory[category.id] ?? BigInt.zero;
      final fixedBudget = fixedBudgetByCategory[category.id] ?? BigInt.zero;
      final fixedSpent = fixedSpentByCategory[category.id] ?? BigInt.zero;
      final values = _calculateValues(
        limit: limit,
        spent: spent,
        fixedBudget: fixedBudget,
        fixedSpent: fixedSpent,
        elapsedDays: elapsedDays,
        totalDays: totalDays,
      );
      categoryResults.add(
        PaceCategoryResult(
          categoryId: category.id,
          name: category.name,
          limitMinorUnits: _toInt(limit),
          spentMinorUnits: _toInt(spent),
          fixedBudgetMinorUnits: _toInt(fixedBudget),
          fixedSpentMinorUnits: _toInt(fixedSpent),
          flexibleLimitMinorUnits: _toInt(values.flexibleLimit),
          flexibleSpentMinorUnits: _toInt(values.flexibleSpent),
          expectedFlexibleSpentMinorUnits: _toInt(values.expectedFlexibleSpent),
          expectedTotalSpentByNowMinorUnits:
              _toInt(fixedBudget + values.expectedFlexibleSpent),
          status: values.status,
        ),
      );
    }

    final bucketResults = <PaceBucketResult>[];
    for (final bucket in bucketInputs) {
      final ids = bucket.categoryIds.toSet();
      final limit = _sumCategories(bucket.categoryIds, categoryById);
      final spent = _sumMap(spentByCategory, ids);
      final fixedBudget = _sumMap(fixedBudgetByCategory, ids);
      final fixedSpent = _sumMap(fixedSpentByCategory, ids);

      if (bucket.isSavings) {
        final progress = limit > BigInt.zero
            ? (spent / limit).clamp(0.0, 1.0).toDouble()
            : null;
        bucketResults.add(
          PaceBucketResult(
            id: bucket.id,
            name: bucket.name,
            isSavings: true,
            limitMinorUnits: _toInt(limit),
            spentMinorUnits: _toInt(spent),
            fixedBudgetMinorUnits: _toInt(fixedBudget),
            fixedSpentMinorUnits: _toInt(fixedSpent),
            flexibleLimitMinorUnits: 0,
            flexibleSpentMinorUnits: 0,
            expectedFlexibleSpentMinorUnits: 0,
            expectedTotalSpentByNowMinorUnits: 0,
            status: null,
            contributedMinorUnits: _toInt(spent),
            contributionTargetMinorUnits: _toInt(limit),
            contributionProgress: progress,
          ),
        );
        continue;
      }

      final values = _calculateValues(
        limit: limit,
        spent: spent,
        fixedBudget: fixedBudget,
        fixedSpent: fixedSpent,
        elapsedDays: elapsedDays,
        totalDays: totalDays,
      );
      bucketResults.add(
        PaceBucketResult(
          id: bucket.id,
          name: bucket.name,
          isSavings: false,
          limitMinorUnits: _toInt(limit),
          spentMinorUnits: _toInt(spent),
          fixedBudgetMinorUnits: _toInt(fixedBudget),
          fixedSpentMinorUnits: _toInt(fixedSpent),
          flexibleLimitMinorUnits: _toInt(values.flexibleLimit),
          flexibleSpentMinorUnits: _toInt(values.flexibleSpent),
          expectedFlexibleSpentMinorUnits: _toInt(values.expectedFlexibleSpent),
          expectedTotalSpentByNowMinorUnits:
              _toInt(fixedBudget + values.expectedFlexibleSpent),
          status: values.status,
          contributedMinorUnits: 0,
          contributionTargetMinorUnits: 0,
          contributionProgress: null,
        ),
      );
    }

    final health = _planHealth(
      categories: categoryResults,
      safeToSpendOverspent: safeToSpendOverspent,
    );

    return PaceResult(
      periodStart: periodStart,
      periodEnd: periodEnd,
      elapsedDays: elapsedDays,
      totalDays: totalDays,
      categories: categoryResults,
      buckets: bucketResults,
      planHealth: health,
    );
  }

  _PaceValues _calculateValues({
    required BigInt limit,
    required BigInt spent,
    required BigInt fixedBudget,
    required BigInt fixedSpent,
    required int elapsedDays,
    required int totalDays,
  }) {
    final flexibleLimit =
        limit > fixedBudget ? limit - fixedBudget : BigInt.zero;
    final flexibleSpent = spent > fixedSpent ? spent - fixedSpent : BigInt.zero;
    final expectedFlexibleSpent =
        flexibleLimit * BigInt.from(elapsedDays) ~/ BigInt.from(totalDays);

    PaceStatus? status;
    if (limit > BigInt.zero) {
      if (spent > limit) {
        status = PaceStatus.exceeded;
        // A zero flexible budget has no pace denominator; only total overspend
        // can change its status.
      } else if (flexibleLimit == BigInt.zero) {
        status = PaceStatus.onTrack;
      } else if (flexibleSpent <= expectedFlexibleSpent) {
        status = PaceStatus.onTrack;
      } else if (flexibleSpent * BigInt.from(watchThresholdDenominator) <=
          expectedFlexibleSpent * BigInt.from(watchThresholdNumerator)) {
        status = PaceStatus.watch;
      } else {
        status = PaceStatus.overPace;
      }

      if (elapsedDays <= earlyPeriodDampingDays &&
          status == PaceStatus.overPace) {
        status = PaceStatus.watch;
      }
    }

    return _PaceValues(
      flexibleLimit: flexibleLimit,
      flexibleSpent: flexibleSpent,
      expectedFlexibleSpent: expectedFlexibleSpent,
      status: status,
    );
  }

  PlanHealthResult _planHealth({
    required List<PaceCategoryResult> categories,
    required bool safeToSpendOverspent,
  }) {
    final exceeded = categories.any(
      (category) => category.status == PaceStatus.exceeded,
    );
    final ahead = categories.any(
      (category) =>
          category.status == PaceStatus.watch ||
          category.status == PaceStatus.overPace,
    );
    final status = exceeded || safeToSpendOverspent
        ? PlanHealthStatus.offTrack
        : ahead
            ? PlanHealthStatus.attention
            : PlanHealthStatus.healthy;

    final flagged = categories
        .where((category) =>
            category.status == PaceStatus.exceeded ||
            category.status == PaceStatus.overPace ||
            category.status == PaceStatus.watch)
        .toList();
    final drivers = status == PlanHealthStatus.healthy
        ? <PaceCategoryResult>[]
        : flagged.isNotEmpty
            ? flagged
            : categories
                .where((category) => category.limitMinorUnits > 0)
                .toList();
    drivers.sort(_compareSeverity);
    return PlanHealthResult(
      status: status,
      drivers: drivers,
      safeToSpendOverspent: safeToSpendOverspent,
    );
  }

  static int _compareSeverity(
    PaceCategoryResult a,
    PaceCategoryResult b,
  ) {
    int rank(PaceStatus? status) => switch (status) {
          PaceStatus.exceeded => 4,
          PaceStatus.overPace => 3,
          PaceStatus.watch => 2,
          PaceStatus.onTrack => 1,
          null => 0,
        };
    final severity = rank(b.status).compareTo(rank(a.status));
    if (severity != 0) return severity;
    final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return name != 0 ? name : a.categoryId.compareTo(b.categoryId);
  }

  List<_BucketInput> _readBuckets(
    Map<String, dynamic>? plan,
    Map<String, BudgetCategory> categoryById,
  ) {
    final rawBuckets = plan?['buckets'];
    if (rawBuckets is! List) return const [];
    final result = <_BucketInput>[];
    for (final raw in rawBuckets) {
      if (raw is! Map) continue;
      final bucket = Map<String, dynamic>.from(raw);
      final isSavings = bucket['type'] == 'saving';
      if (!isSavings && bucket['type'] != 'spending') continue;
      final ids = (bucket['categoryIds'] as List? ?? const [])
          .whereType<String>()
          .where(categoryById.containsKey)
          .toSet()
          .toList(growable: false);
      if (ids.isEmpty) continue;
      result.add(
        _BucketInput(
          id: bucket['id'] as String? ?? 'bucket_${result.length}',
          name: bucket['name'] as String? ?? 'Budget',
          isSavings: isSavings,
          categoryIds: ids,
        ),
      );
    }
    return result;
  }

  static BigInt _sumCategories(
    List<String> ids,
    Map<String, BudgetCategory> categoryById,
  ) =>
      ids.fold<BigInt>(
        BigInt.zero,
        (sum, id) =>
            sum + BigInt.from(categoryById[id]?.monthlyLimitMinorUnits ?? 0),
      );

  static BigInt _sumMap(Map<String, BigInt> values, Set<String> ids) =>
      ids.fold<BigInt>(
        BigInt.zero,
        (sum, id) => sum + (values[id] ?? BigInt.zero),
      );

  static int _toInt(BigInt value) {
    final maximum = BigInt.from(MoneyUnits.maximumSafeMinorUnits);
    if (value > maximum) return MoneyUnits.maximumSafeMinorUnits;
    if (value < -maximum) return -MoneyUnits.maximumSafeMinorUnits;
    return value.toInt();
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

class _PaceValues {
  const _PaceValues({
    required this.flexibleLimit,
    required this.flexibleSpent,
    required this.expectedFlexibleSpent,
    required this.status,
  });

  final BigInt flexibleLimit;
  final BigInt flexibleSpent;
  final BigInt expectedFlexibleSpent;
  final PaceStatus? status;
}

class _BucketInput {
  const _BucketInput({
    required this.id,
    required this.name,
    required this.isSavings,
    required this.categoryIds,
  });

  final String id;
  final String name;
  final bool isSavings;
  final List<String> categoryIds;
}

int _positiveDifference(int a, int b) => a > b ? a - b : 0;
