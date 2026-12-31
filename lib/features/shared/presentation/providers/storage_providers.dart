import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/data_sources/budget_storage_data_source.dart';
import '../../data/storage_event_listener.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in ProviderScope');
});

final storageChangesProvider = StreamProvider<int>((ref) {
  return listenForStorageChanges();
});

final budgetStorageDataSourceProvider =
    Provider<BudgetStorageDataSource>((ref) {
  return SharedPreferencesBudgetDataSource(
      ref.watch(sharedPreferencesProvider));
});

// Same-tab writes do not produce browser storage events. Narrow revisions
// refresh derived calculations without watching CRUD notifiers while loading.
final localTransactionChangesProvider = StateProvider<int>((ref) => 0);
final localCategoryChangesProvider = StateProvider<int>((ref) => 0);
final localRecurringRuleChangesProvider = StateProvider<int>((ref) => 0);
final localBudgetPlanChangesProvider = StateProvider<int>((ref) => 0);
final localGoalChangesProvider = StateProvider<int>((ref) => 0);

void notifyLocalTransactionChanged(Ref ref) {
  ref.read(localTransactionChangesProvider.notifier).state++;
}

void notifyLocalCategoryChanged(Ref ref) {
  ref.read(localCategoryChangesProvider.notifier).state++;
}

void notifyLocalRecurringRulesChanged(Ref ref) {
  ref.read(localRecurringRuleChangesProvider.notifier).state++;
}

void notifyLocalBudgetPlanChanged(Ref ref) {
  ref.read(localBudgetPlanChangesProvider.notifier).state++;
}

void notifyLocalGoalsChanged(Ref ref) {
  ref.read(localGoalChangesProvider.notifier).state++;
}

void notifyAllLocalBudgetDataChanged(Ref ref) {
  notifyLocalTransactionChanged(ref);
  notifyLocalCategoryChanged(ref);
  notifyLocalRecurringRulesChanged(ref);
  notifyLocalBudgetPlanChanged(ref);
  notifyLocalGoalsChanged(ref);
}
