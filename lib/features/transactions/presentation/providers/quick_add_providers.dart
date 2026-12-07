import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../dashboard/domain/calculations/safe_to_spend_calculator.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/services/merchant_category_memory.dart';
import '../../domain/services/quick_add_category_suggester.dart';
import '../../domain/services/quick_add_preview_calculator.dart';
import 'transaction_providers.dart';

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

/// A memoized, transient index of merchant/category associations.
///
/// It is rebuilt only when the transaction list, active categories, or
/// injected clock changes. The index is never persisted or logged.
final merchantCategoryMemoryIndexProvider =
    FutureProvider<MerchantCategoryMemoryIndex>((ref) async {
  final transactions =
      ref.watch(transactionListNotifierProvider).valueOrNull ??
          const <MoneyTransaction>[];
  final categories =
      ref.watch(categoryListNotifierProvider).valueOrNull ??
          const <BudgetCategory>[];
  return MerchantCategoryMemoryIndex.build(
    transactions: transactions,
    categories: categories,
    now: ref.watch(safeToSpendClockProvider)(),
  );
});

final quickAddPreviewProvider = FutureProvider.autoDispose
    .family<QuickAddPreview?, int>((ref, amountMinorUnits) async {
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
