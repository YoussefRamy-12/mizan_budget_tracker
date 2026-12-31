import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../categories/domain/entities/budget_category.dart';

import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../data/repositories/goal_repository_impl.dart';
import '../../domain/repositories/goal_repository.dart';
import '../../domain/services/goal_calculator.dart';

final goalClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepositoryImpl(
    ref.watch(budgetStorageDataSourceProvider),
    onGoalsChanged: () => notifyLocalGoalsChanged(ref),
    onTransactionsChanged: () => notifyLocalTransactionChanged(ref),
  );
});

final allGoalProgressProvider = FutureProvider<List<GoalProgress>>((ref) async {
  ref.watch(storageChangesProvider);
  ref.watch(localTransactionChangesProvider);
  ref.watch(localCategoryChangesProvider);
  ref.watch(localBudgetPlanChangesProvider);
  ref.watch(localGoalChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  final now = ref.watch(goalClockProvider)();
  final savingIds = _savingCategoryIds(state);
  return state.goals.map((goal) {
    final resolved = savingIds.contains(goal.categoryId)
        ? goal.categoryId
        : savingIds.isEmpty
            ? null
            : savingIds.first;
    final effectiveGoal =
        resolved == null ? goal : goal.copyWith(categoryId: resolved);
    return GoalCalculator.calculate(
      goal: effectiveGoal,
      transactions: state.transactions,
      now: now,
      resolvedCategoryId: resolved,
    );
  }).toList();
});

final savingGoalCategoriesProvider =
    FutureProvider<List<BudgetCategory>>((ref) async {
  ref.watch(storageChangesProvider);
  ref.watch(localCategoryChangesProvider);
  ref.watch(localBudgetPlanChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  final byId = {for (final category in state.categories) category.id: category};
  final plan = state.settings['plan'];
  if (plan is! Map || plan['buckets'] is! List) return const [];
  final result = <BudgetCategory>[];
  final seen = <String>{};
  for (final bucket in plan['buckets'] as List) {
    if (bucket is! Map ||
        bucket['type'] != 'saving' ||
        bucket['categoryIds'] is! List) {
      continue;
    }
    for (final id in bucket['categoryIds'] as List) {
      if (id is String && seen.add(id) && byId.containsKey(id)) {
        result.add(byId[id]!);
      }
    }
  }
  return result;
});

final activeGoalProgressProvider =
    Provider<AsyncValue<List<GoalProgress>>>((ref) {
  final goalsAsync = ref.watch(allGoalProgressProvider);
  return goalsAsync.when<AsyncValue<List<GoalProgress>>>(
    skipLoadingOnRefresh: true,
    skipLoadingOnReload: true,
    data: (goals) => AsyncData(
      goals.where((progress) => !progress.goal.isArchived).toList(),
    ),
    loading: () => const AsyncLoading(),
    error: (error, stackTrace) => AsyncError(error, stackTrace),
  );
});

List<String> _savingCategoryIds(BudgetStoredState state) {
  final plan = state.settings['plan'];
  if (plan is! Map || plan['buckets'] is! List) return const [];
  final categoryIds = state.categories.map((category) => category.id).toSet();
  final result = <String>[];
  for (final bucket in plan['buckets'] as List) {
    if (bucket is Map &&
        bucket['type'] == 'saving' &&
        bucket['categoryIds'] is List) {
      for (final id in bucket['categoryIds'] as List) {
        if (id is String && categoryIds.contains(id) && !result.contains(id)) {
          result.add(id);
        }
      }
    }
  }
  return result;
}
