import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../domain/entities/budget_category.dart';
import '../../domain/repositories/category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  CategoryRepositoryImpl(this._storageDataSource);

  final BudgetStorageDataSource _storageDataSource;

  @override
  Future<List<BudgetCategory>> getCategories() async {
    // loadState reloads SharedPreferences immediately before this read-modify-write.
    final state = await _storageDataSource.loadState();
    return state.categories;
  }

  @override
  Future<void> addCategory(BudgetCategory category) async {
    final state = await _storageDataSource.loadState();
    final updatedCategories = [...state.categories, category];
    await _storageDataSource.saveState(
      state.copyWith(categories: updatedCategories),
    );
  }

  @override
  Future<void> updateCategory(BudgetCategory category) async {
    final state = await _storageDataSource.loadState();
    final updatedCategories = state.categories.map((c) {
      return c.id == category.id ? category : c;
    }).toList();
    await _storageDataSource.saveState(
      state.copyWith(categories: updatedCategories),
    );
  }
}
