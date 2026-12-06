import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../categories/domain/entities/budget_category.dart';
import '../../../dashboard/domain/calculations/safe_to_spend_calculator.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/entities/tx_type.dart';
import '../../domain/services/quick_add_category_suggester.dart';
import '../../domain/services/quick_add_preview_calculator.dart';

final quickAddSuggestedCategoriesProvider =
    FutureProvider<List<BudgetCategory>>((ref) async {
  ref.watch(storageChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  return QuickAddCategorySuggester.suggest(
    categories: state.categories,
    transactions: state.transactions,
    now: ref.watch(safeToSpendClockProvider)(),
    plan: state.settings['plan'] is Map
        ? Map<String, dynamic>.from(state.settings['plan'] as Map)
        : null,
  );
});

final quickAddPreviewProvider =
    FutureProvider.autoDispose.family<QuickAddPreview?, int>((ref, amountMinorUnits) async {
  ref.watch(storageChangesProvider);
  final state = await ref.watch(budgetStorageDataSourceProvider).loadState();
  final result = SafeToSpendCalculator(
    clock: ref.watch(safeToSpendClockProvider),
  ).calculate(
    categories: state.categories,
    transactions: state.transactions,
    recurringRules: state.recurringRules,
    plan: state.settings['plan'] is Map
        ? Map<String, dynamic>.from(state.settings['plan'] as Map)
        : null,
    hypotheticalExpenseMinorUnits: amountMinorUnits,
  );
  return QuickAddPreviewCalculator.fromSafeToSpend(result);
});
