import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:budget_glass/features/categories/data/repositories/category_repository_impl.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

class _MutableStorage implements BudgetStorageDataSource {
  BudgetStoredState state;
  _MutableStorage(this.state);
  @override
  Future<BudgetStoredState> loadState() async => state;
  @override
  Future<void> saveState(BudgetStoredState value) async {
    state = value;
  }
}

void main() {
  final date = DateTime(2026, 10, 20);
  test(
      'transaction read-modify-write retains changes made before its fresh read',
      () async {
    final category =
        BudgetCategory(id: 'food', name: 'Food', iconCode: 1, colorValue: 1);
    final first = MoneyTransaction(
        id: 'first',
        title: 'First',
        categoryId: 'food',
        amount: 1,
        type: TxType.expense,
        date: date);
    final second = MoneyTransaction(
        id: 'second',
        title: 'Second',
        categoryId: 'food',
        amount: 2,
        type: TxType.expense,
        date: date);
    final third = MoneyTransaction(
        id: 'third',
        title: 'Third',
        categoryId: 'food',
        amount: 3,
        type: TxType.expense,
        date: date);
    final storage = _MutableStorage(
        BudgetStoredState(categories: [category], transactions: [first]));
    final repo = TransactionRepositoryImpl(storage);
    // Simulate another tab writing after this repository was constructed.
    storage.state = storage.state.copyWith(transactions: [second, first]);
    await repo.addTransaction(third);
    expect(storage.state.transactions.map((t) => t.id),
        ['third', 'second', 'first']);
  });

  test('category read-modify-write retains changes made before its fresh read',
      () async {
    final first =
        BudgetCategory(id: 'food', name: 'Food', iconCode: 1, colorValue: 1);
    final second = BudgetCategory(
        id: 'travel', name: 'Travel', iconCode: 2, colorValue: 2);
    final storage = _MutableStorage(
        BudgetStoredState(categories: [first], transactions: const []));
    final repo = CategoryRepositoryImpl(storage);
    storage.state = storage.state.copyWith(categories: [first, second]);
    final third =
        BudgetCategory(id: 'fun', name: 'Fun', iconCode: 3, colorValue: 3);
    await repo.addCategory(third);
    expect(
        storage.state.categories.map((c) => c.id), ['food', 'travel', 'fun']);
  });
}
