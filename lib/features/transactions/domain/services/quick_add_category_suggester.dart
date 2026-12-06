import '../../../categories/domain/entities/budget_category.dart';
import '../entities/money_transaction.dart';
import '../entities/tx_type.dart';

/// Ranks currently available categories using expense activity in the
/// inclusive 60-calendar-day window ending today.
///
/// Score = 50% normalized transaction frequency + 50% normalized recency.
/// Recency is the sum of (60 - age in days) for each eligible transaction.
/// Categories with no history are returned in persisted plan order, followed
/// by any unassigned categories in their stored category order.
abstract final class QuickAddCategorySuggester {
  static const int lookbackDays = 60;
  static const int defaultLimit = 5;

  static List<BudgetCategory> suggest({
    required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions,
    required DateTime now,
    required Map<String, dynamic>? plan,
    int limit = defaultLimit,
  }) {
    if (categories.isEmpty || limit <= 0) return const [];

    final activeById = {
      for (final category in categories) category.id: category
    };
    final today = DateTime(now.year, now.month, now.day);
    final firstDay = today.subtract(const Duration(days: lookbackDays - 1));
    final frequency = <String, int>{};
    final recency = <String, int>{};

    for (final transaction in transactions) {
      if (transaction.type != TxType.expense ||
          !activeById.containsKey(transaction.categoryId)) {
        continue;
      }
      final date = DateTime(
        transaction.date.year,
        transaction.date.month,
        transaction.date.day,
      );
      if (date.isBefore(firstDay) || date.isAfter(today)) continue;
      final age = today.difference(date).inDays;
      frequency.update(transaction.categoryId, (value) => value + 1,
          ifAbsent: () => 1);
      recency.update(
          transaction.categoryId, (value) => value + lookbackDays - age,
          ifAbsent: () => lookbackDays - age);
    }

    if (frequency.isEmpty) {
      return _planOrder(categories, plan).take(limit).toList(growable: false);
    }

    final maxFrequency = frequency.values.reduce((a, b) => a > b ? a : b);
    final maxRecency = recency.values.reduce((a, b) => a > b ? a : b);
    final ranked = categories.toList()
      ..sort((a, b) {
        final aScore =
            _score(a.id, frequency, recency, maxFrequency, maxRecency);
        final bScore =
            _score(b.id, frequency, recency, maxFrequency, maxRecency);
        final scoreOrder = bScore.compareTo(aScore);
        if (scoreOrder != 0) return scoreOrder;
        final nameOrder = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return nameOrder != 0 ? nameOrder : a.id.compareTo(b.id);
      });
    return ranked.take(limit).toList(growable: false);
  }

  static double _score(
    String id,
    Map<String, int> frequency,
    Map<String, int> recency,
    int maxFrequency,
    int maxRecency,
  ) {
    final frequencyScore = (frequency[id] ?? 0) / maxFrequency;
    final recencyScore = (recency[id] ?? 0) / maxRecency;
    return (frequencyScore + recencyScore) / 2;
  }

  static List<BudgetCategory> _planOrder(
    List<BudgetCategory> categories,
    Map<String, dynamic>? plan,
  ) {
    final byId = {for (final category in categories) category.id: category};
    final ordered = <BudgetCategory>[];
    final seen = <String>{};
    final rawBuckets = plan?['buckets'];
    if (rawBuckets is List) {
      for (final raw in rawBuckets) {
        if (raw is! Map) continue;
        final ids = raw['categoryIds'];
        if (ids is! List) continue;
        for (final id in ids.whereType<String>()) {
          final category = byId[id];
          if (category != null && seen.add(id)) ordered.add(category);
        }
      }
    }
    for (final category in categories) {
      if (seen.add(category.id)) ordered.add(category);
    }
    return ordered;
  }
}
