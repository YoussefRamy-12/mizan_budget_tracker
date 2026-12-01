import '../../../categories/domain/entities/budget_category.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import 'budget_plan_calculator.dart';

class BudgetLimitChange {
  const BudgetLimitChange({
    required this.categoryId,
    required this.categoryName,
    required this.oldLimitMinor,
    required this.newLimitMinor,
  });

  final String categoryId;
  final String categoryName;
  final int oldLimitMinor;
  final int newLimitMinor;
}

class BudgetPlanRecalculator {
  const BudgetPlanRecalculator(this._storage);

  final BudgetStorageDataSource _storage;

  Future<List<BudgetLimitChange>> preview() async {
    final state = await _storage.loadState();
    final settings = state.settings;
    final income = settings['monthlyIncomeMinor'] as int? ?? 0;
    final plan = settings['plan'];
    if (income <= 0 || plan is! Map || plan['buckets'] is! List) {
      throw StateError(
          'A saved plan and positive monthly income are required.');
    }

    final categoriesById = {
      for (final category in state.categories) category.id: category,
    };
    final buckets = (plan['buckets'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final allocations = BudgetPlanCalculator.allocateBuckets(
      income,
      buckets.map((bucket) => bucket['percentage'] as int).toList(),
    );
    final changes = <BudgetLimitChange>[];
    for (var i = 0; i < buckets.length; i++) {
      final ids = (buckets[i]['categoryIds'] as List).cast<String>();
      final split = BudgetPlanCalculator.splitBucketEqually(
        allocations[i],
        ids.length,
      );
      for (var j = 0; j < ids.length; j++) {
        final category = categoriesById[ids[j]];
        if (category == null) {
          throw StateError('A plan category is missing from local storage.');
        }
        changes.add(BudgetLimitChange(
          categoryId: category.id,
          categoryName: category.name,
          oldLimitMinor: category.monthlyLimitMinorUnits,
          newLimitMinor: split[j],
        ));
      }
    }
    return changes;
  }

  Future<void> apply() async {
    final changes = await preview();
    final state = await _storage.loadState();
    final byId = {for (final change in changes) change.categoryId: change};
    final updated = state.categories.map((BudgetCategory category) {
      final change = byId[category.id];
      return change == null
          ? category
          : category.copyWith(
              monthlyLimitMinorUnits: change.newLimitMinor,
            );
    }).toList();
    await _storage.saveState(state.copyWith(categories: updated));
  }
}
