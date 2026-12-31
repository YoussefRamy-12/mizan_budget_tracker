import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/presentation/providers/storage_providers.dart';
import '../../domain/calculations/safe_to_spend_calculator.dart';

final safeToSpendClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final safeToSpendResultProvider =
    FutureProvider<SafeToSpendResult>((ref) async {
  ref.watch(storageChangesProvider);
  ref.watch(localTransactionChangesProvider);
  ref.watch(localCategoryChangesProvider);
  ref.watch(localRecurringRuleChangesProvider);
  ref.watch(localBudgetPlanChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  return SafeToSpendCalculator(
    clock: ref.watch(safeToSpendClockProvider),
  ).calculate(
    categories: state.categories,
    transactions: state.transactions,
    recurringRules: state.recurringRules,
    plan: state.settings['plan'] is Map
        ? Map<String, dynamic>.from(state.settings['plan'] as Map)
        : null,
  );
});
