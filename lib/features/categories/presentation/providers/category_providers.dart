import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../data/repositories/category_repository_impl.dart';
import '../../domain/entities/budget_category.dart';
import '../../domain/repositories/category_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  final storage = ref.watch(budgetStorageDataSourceProvider);
  return CategoryRepositoryImpl(storage);
});

class CategoryListNotifier extends AsyncNotifier<List<BudgetCategory>> {
  @override
  Future<List<BudgetCategory>> build() async {
    ref.listen(storageChangesProvider, (previous, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    final repo = ref.watch(categoryRepositoryProvider);
    return repo.getCategories();
  }

  Future<void> addCategory(BudgetCategory category) async {
    final repo = ref.read(categoryRepositoryProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.addCategory(category);
      return repo.getCategories();
    });
  }

  Future<void> updateCategory(BudgetCategory category) async {
    final repo = ref.read(categoryRepositoryProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.updateCategory(category);
      return repo.getCategories();
    });
  }

  Future<void> updateLimit(String categoryId, int newLimitMinorUnits) async {
    final currentCategories = state.valueOrNull ?? [];
    final existing = currentCategories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => throw ArgumentError('Category $categoryId not found'),
    );
    await updateCategory(existing.copyWith(monthlyLimitMinorUnits: newLimitMinorUnits));
  }
}

final categoryListNotifierProvider =
    AsyncNotifierProvider<CategoryListNotifier, List<BudgetCategory>>(
  CategoryListNotifier.new,
);

final categoriesMapProvider = Provider<Map<String, BudgetCategory>>((ref) {
  final categoriesAsync = ref.watch(categoryListNotifierProvider);
  final categories = categoriesAsync.valueOrNull ?? [];
  return {for (final c in categories) c.id: c};
});
