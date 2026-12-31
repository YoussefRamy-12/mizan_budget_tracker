import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/presentation/providers/storage_providers.dart';
import '../../domain/calculations/pace_calculator.dart';
import '../../domain/calculations/safe_to_spend_calculator.dart';

final paceClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final paceResultProvider = FutureProvider<PaceResult>((ref) async {
  ref.watch(storageChangesProvider);
  ref.watch(localTransactionChangesProvider);
  ref.watch(localCategoryChangesProvider);
  ref.watch(localRecurringRuleChangesProvider);
  ref.watch(localBudgetPlanChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  final clock = ref.watch(paceClockProvider);
  final now = clock();
  final plan = state.settings['plan'] is Map
      ? Map<String, dynamic>.from(state.settings['plan'] as Map)
      : null;
  final safeToSpend = SafeToSpendCalculator(
    clock: () => now,
  ).calculate(
    categories: state.categories,
    transactions: state.transactions,
    recurringRules: state.recurringRules,
    plan: plan,
  );

  return PaceCalculator(clock: () => now).calculate(
    categories: state.categories,
    transactions: state.transactions,
    recurringRules: state.recurringRules,
    plan: plan,
    safeToSpendOverspent: safeToSpend.status == SafeToSpendStatus.overspent,
  );
});
