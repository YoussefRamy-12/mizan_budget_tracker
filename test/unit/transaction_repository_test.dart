import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/budgets/domain/calculations/budget_calculator.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late BudgetStorageDataSource dataSource;
  late TransactionRepositoryImpl repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dataSource = SharedPreferencesBudgetDataSource(prefs);
    repository = TransactionRepositoryImpl(dataSource);
  });

  Future<void> seedCategories() async {
    final state = await dataSource.loadState();
    await dataSource.saveState(state.copyWith(categories: [
      const BudgetCategory.minorUnits(
        id: 'food',
        name: 'Food',
        iconCode: 1,
        colorValue: 1,
        monthlyLimitMinorUnits: 100000,
      ),
      const BudgetCategory.minorUnits(
        id: 'fun',
        name: 'Fun',
        iconCode: 2,
        colorValue: 2,
        monthlyLimitMinorUnits: 50000,
      ),
      const BudgetCategory.minorUnits(
        id: 'transport',
        name: 'Transport',
        iconCode: 3,
        colorValue: 3,
        monthlyLimitMinorUnits: 50000,
      ),
    ]));
  }

  Future<void> seedTransactions() async {
    await seedCategories();
    final state = await dataSource.loadState();
    await dataSource.saveState(state.copyWith(transactions: [
      MoneyTransaction(
        id: 'demo1',
        title: 'Coffee',
        categoryId: 'food',
        amount: 85,
        type: TxType.expense,
        date: DateTime(2026, 12, 1),
      ),
      MoneyTransaction(
        id: 'demo2',
        title: 'Metro & ride',
        categoryId: 'transport',
        amount: 45,
        type: TxType.expense,
        date: DateTime(2026, 12, 2),
      ),
      MoneyTransaction(
        id: 'demo3',
        title: 'Monthly salary',
        categoryId: 'income',
        amount: 10000,
        type: TxType.income,
        date: DateTime(2026, 12, 3),
      ),
      MoneyTransaction(
        id: 'demo4',
        title: 'Groceries',
        categoryId: 'food',
        amount: 430,
        type: TxType.expense,
        date: DateTime(2026, 12, 4),
      ),
    ]));
  }

  test('getTransactions returns an empty list for fresh storage', () async {
    final transactions = await repository.getTransactions();
    expect(transactions, isEmpty);
  });

  test('addTransaction inserts new transaction at the beginning', () async {
    await seedCategories();
    final newTx = MoneyTransaction(
      id: 'tx_test_1',
      title: 'Books',
      categoryId: 'fun',
      amount: 150,
      type: TxType.expense,
      date: DateTime(2026, 12, 5),
    );

    await repository.addTransaction(newTx);

    final transactions = await repository.getTransactions();
    expect(transactions, hasLength(1));
    expect(transactions.first.id, 'tx_test_1');
    expect(transactions.first.title, 'Books');
  });

  test('updateTransaction modifies matching transaction preserving ID',
      () async {
    await seedTransactions();
    final initialList = await repository.getTransactions();
    final target = initialList.firstWhere((t) => t.id == 'demo1');

    final updated = target.copyWith(
      title: 'Specialty Espresso',
      amount: 110,
      note: 'Added notes',
    );

    await repository.updateTransaction(updated);

    final afterUpdate = await repository.getTransactions();
    expect(afterUpdate.length, initialList.length);

    final result = afterUpdate.firstWhere((t) => t.id == 'demo1');
    expect(result.id, 'demo1');
    expect(result.title, 'Specialty Espresso');
    expect(result.amount, 110);
    expect(result.note, 'Added notes');
    expect(result.categoryId, target.categoryId);
    expect(result.type, target.type);
  });

  test('recalculation reflects edited amount and category expenses', () async {
    await seedTransactions();
    final initial = await repository.getTransactions();
    final foodExpensesBefore =
        BudgetCalculator.calculateCategoryExpenses(initial, 'food');

    final coffee = initial.firstWhere((t) => t.id == 'demo1');
    await repository.updateTransaction(coffee.copyWith(amount: 200));

    final updatedList = await repository.getTransactions();
    final foodExpensesAfter =
        BudgetCalculator.calculateCategoryExpenses(updatedList, 'food');

    expect(foodExpensesAfter, foodExpensesBefore - 85 + 200);
  });

  test('deleteTransaction removes transaction by id', () async {
    await seedTransactions();
    await repository.deleteTransaction('demo1');

    final transactions = await repository.getTransactions();
    expect(transactions, hasLength(3));
    expect(transactions.any((t) => t.id == 'demo1'), isFalse);
  });

  test('re-adding a deleted transaction preserves an intervening write',
      () async {
    await seedTransactions();
    final initial = await repository.getTransactions();
    final original =
        initial.firstWhere((transaction) => transaction.id == 'demo1');

    await repository.deleteTransaction(original.id);

    final intervening = MoneyTransaction(
      id: 'intervening-write',
      title: 'Lunch',
      categoryId: 'food',
      amount: 120,
      type: TxType.expense,
      date: DateTime(2026, 12, 6),
      note: 'Saved after deletion',
    );
    await repository.addTransaction(intervening);
    await repository.addTransaction(original);

    final restored = await repository.getTransactions();
    expect(restored, contains(original));
    expect(restored, contains(intervening));
    expect(restored.where((transaction) => transaction.id == original.id),
        hasLength(1));
  });

  test('deleting a transaction updates recalculation accurately', () async {
    await seedTransactions();
    final beforeDelete = await repository.getTransactions();
    final totalExpensesBefore =
        BudgetCalculator.calculateTotalExpenses(beforeDelete);

    await repository.deleteTransaction('demo2');

    final afterDelete = await repository.getTransactions();
    final totalExpensesAfter =
        BudgetCalculator.calculateTotalExpenses(afterDelete);

    expect(totalExpensesAfter, totalExpensesBefore - 45);
  });
}
