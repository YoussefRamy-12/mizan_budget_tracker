import '../entities/budget_category.dart';

abstract class CategoryRepository {
  Future<List<BudgetCategory>> getCategories();
  Future<void> addCategory(BudgetCategory category);
  Future<void> updateCategory(BudgetCategory category);
}
