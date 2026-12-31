import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';

final quickSetupStateProvider = FutureProvider<BudgetStoredState>((ref) {
  return ref.read(budgetStorageDataSourceProvider).loadState();
});

final quickSetupControllerProvider = Provider<QuickSetupController>((ref) {
  return QuickSetupController(
    ref.read(budgetStorageDataSourceProvider),
    ref,
  );
});

class QuickSetupController {
  QuickSetupController(this._storage, this._ref);

  final BudgetStorageDataSource _storage;
  final Ref _ref;

  Future<void> saveDraft(Map<String, dynamic> draft) async {
    final state = await _storage.loadState();
    final settings = <String, dynamic>{
      ...state.settings,
      'setupCompleted': false,
      'setupStep': draft['stepName'] as String? ?? 'welcome',
      'draft': draft,
    };
    await _storage.saveState(state.copyWith(settings: settings));
    _ref.invalidate(quickSetupStateProvider);
  }

  Future<void> completeSetup({
    required int incomeMinor,
    required String planName,
    required List<Map<String, dynamic>> buckets,
    bool replaceExisting = false,
  }) async {
    final state = await _storage.loadState();
    final categories = <BudgetCategory>[];
    final persistedBuckets = <Map<String, dynamic>>[];
    final now = DateTime.now().microsecondsSinceEpoch;
    final existingCategoriesById = {
      for (final category in state.categories) category.id: category,
    };

    for (var bucketIndex = 0; bucketIndex < buckets.length; bucketIndex++) {
      final bucket = Map<String, dynamic>.from(buckets[bucketIndex]);
      final rawCategories = bucket['categories'] as List;
      final bucketCategories = <Map<String, dynamic>>[];
      for (var categoryIndex = 0;
          categoryIndex < rawCategories.length;
          categoryIndex++) {
        final row =
            Map<String, dynamic>.from(rawCategories[categoryIndex] as Map);
        final requestedId = row['id'] as String?;
        final existing =
            requestedId == null ? null : existingCategoriesById[requestedId];
        final id = existing?.id ?? 'setup_${now}_${bucketIndex}_$categoryIndex';
        final amount = row['amountMinor'] as int;
        final name = (row['name'] as String).trim();
        categories.add(existing == null
            ? BudgetCategory.minorUnits(
                id: id,
                name: name,
                iconCode: Icons.category.codePoint,
                colorValue: const Color(0xFF8975E8).toARGB32(),
                monthlyLimitMinorUnits: amount,
              )
            : existing.copyWith(
                name: name,
                monthlyLimitMinorUnits: amount,
              ));
        bucketCategories.add({'id': id, 'name': name});
      }
      persistedBuckets.add({
        'id': bucket['id'],
        'name': bucket['name'],
        'percentage': bucket['percentage'],
        'type': bucket['type'],
        'categoryIds': bucketCategories.map((row) => row['id']).toList(),
      });
    }

    final referencedCategoryIds = state.transactions
        .where((transaction) => transaction.categoryId != 'income')
        .map((transaction) => transaction.categoryId)
        .toSet();
    final updatedCategoryIds =
        categories.map((category) => category.id).toSet();
    final retainedLegacy = replaceExisting
        ? state.categories
            .where((category) =>
                referencedCategoryIds.contains(category.id) &&
                !updatedCategoryIds.contains(category.id))
            .map((category) => category.copyWith(monthlyLimitMinorUnits: 0))
            .toList()
        : state.categories
            .where((category) => !updatedCategoryIds.contains(category.id))
            .toList();
    final committedCategories = [...retainedLegacy, ...categories];

    final settings = <String, dynamic>{
      ...state.settings,
      'setupCompleted': true,
      'setupStep': 'finish',
      'monthlyIncomeMinor': incomeMinor,
      'currency': 'EGP',
      'plan': {'name': planName, 'buckets': persistedBuckets},
      'draft': null,
    };

    // One JSON write commits categories, limits, plan settings and completion.
    await _storage.saveState(
      state.copyWith(categories: committedCategories, settings: settings),
    );
    _ref.invalidate(categoryListNotifierProvider);
    _ref.invalidate(transactionListNotifierProvider);
    notifyLocalCategoryChanged(_ref);
    notifyLocalBudgetPlanChanged(_ref);
    _ref.invalidate(quickSetupStateProvider);
  }
}
