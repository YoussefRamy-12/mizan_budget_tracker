import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/budgets/domain/calculations/budget_calculator.dart';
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

  test('getTransactions returns seeded demo transactions on initial load',
      () async {
    final transactions = await repository.getTransactions();
    expect(transactions.length, 4);
    expect(transactions.map((t) => t.id),
        containsAll(['demo1', 'demo2', 'demo3', 'demo4']));
  });

  test('addTransaction inserts new transaction at the beginning', () async {
    final now = DateTime.now();
    final newTx = MoneyTransaction(
      id: 'tx_test_1',
      title: 'Books',
      categoryId: 'fun',
      amount: 150.0,
      type: TxType.expense,
      date: now,
    );

    await repository.addTransaction(newTx);

    final transactions = await repository.getTransactions();
    expect(transactions.length, 5);
    expect(transactions.first.id, 'tx_test_1');
    expect(transactions.first.title, 'Books');
  });

  test('updateTransaction modifies matching transaction preserving ID',
      () async {
    final initialList = await repository.getTransactions();
    final target = initialList.firstWhere((t) => t.id == 'demo1');

    final updated = target.copyWith(
      title: 'Specialty Espresso',
      amount: 110.0,
      note: 'Added notes',
    );

    await repository.updateTransaction(updated);

    final afterUpdate = await repository.getTransactions();
    expect(afterUpdate.length, initialList.length);

    final result = afterUpdate.firstWhere((t) => t.id == 'demo1');
    expect(result.id, 'demo1');
    expect(result.title, 'Specialty Espresso');
    expect(result.amount, 110.0);
    expect(result.note, 'Added notes');
    expect(result.categoryId, target.categoryId);
    expect(result.type, target.type);
  });

  test('recalculation reflects edited amount and category expenses', () async {
    final initial = await repository.getTransactions();
    final foodExpensesBefore =
        BudgetCalculator.calculateCategoryExpenses(initial, 'food');

    final coffee = initial.firstWhere((t) => t.id == 'demo1');
    // Change coffee from 85 to 200
    await repository.updateTransaction(coffee.copyWith(amount: 200));

    final updatedList = await repository.getTransactions();
    final foodExpensesAfter =
        BudgetCalculator.calculateCategoryExpenses(updatedList, 'food');

    expect(foodExpensesAfter, foodExpensesBefore - 85 + 200);
  });

  test('deleteTransaction removes transaction by id', () async {
    await repository.deleteTransaction('demo1');

    final transactions = await repository.getTransactions();
    expect(transactions.length, 3);
    expect(transactions.any((t) => t.id == 'demo1'), isFalse);
  });

  test('deleting a transaction updates recalculation accurately', () async {
    final beforeDelete = await repository.getTransactions();
    final totalExpensesBefore =
        BudgetCalculator.calculateTotalExpenses(beforeDelete);

    // Delete demo2 (Metro & ride, 45 EGP)
    await repository.deleteTransaction('demo2');

    final afterDelete = await repository.getTransactions();
    final totalExpensesAfter =
        BudgetCalculator.calculateTotalExpenses(afterDelete);

    expect(totalExpensesAfter, totalExpensesBefore - 45);
  });
}
