import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget_glass/features/backup/domain/entities/backup_data.dart';
import 'package:budget_glass/features/backup/presentation/providers/backup_providers.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/pace_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/safe_to_spend_providers.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/presentation/providers/goal_providers.dart';
import 'package:budget_glass/features/onboarding/presentation/dialogs/budget_plan_management_dialog.dart';
import 'package:budget_glass/features/onboarding/presentation/providers/quick_setup_providers.dart';
import 'package:budget_glass/features/onboarding/presentation/quick_setup_strings.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/recurring/presentation/providers/recurring_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

class _MemoryStorage implements BudgetStorageDataSource {
  _MemoryStorage(this.state);

  BudgetStoredState state;

  @override
  Future<BudgetStoredState> loadState() async => state;

  @override
  Future<void> saveState(BudgetStoredState value) async {
    state = value;
  }
}

final _now = DateTime(2026, 12, 15);
final _yesterday = DateTime(2026, 12, 14);

BudgetCategory _category(String id, String name, int limit) =>
    BudgetCategory.minorUnits(
      id: id,
      name: name,
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: limit,
    );

Map<String, dynamic> _plan() => {
      'name': 'Test plan',
      'buckets': [
        {
          'id': 'spending',
          'name': 'Spending',
          'percentage': 70,
          'type': 'spending',
          'categoryIds': ['food'],
        },
        {
          'id': 'saving',
          'name': 'Savings',
          'percentage': 30,
          'type': 'saving',
          'categoryIds': ['savings'],
        },
      ],
    };

BudgetStoredState _initialState() => BudgetStoredState(
      categories: [
        _category('food', 'Food', 7000),
        _category('savings', 'Savings', 3000),
      ],
      transactions: const [],
      goals: [
        Goal(
          id: 'goal',
          name: 'Emergency fund',
          targetPiastres: 10000,
          categoryId: 'savings',
          createdAt: DateTime(2026, 12, 1),
        ),
      ],
      settings: {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 10000,
        'currency': 'EGP',
        'plan': _plan(),
        'draft': null,
      },
    );

ProviderContainer _container(_MemoryStorage storage) => ProviderContainer(
      overrides: [
        budgetStorageDataSourceProvider.overrideWithValue(storage),
        storageChangesProvider.overrideWith((ref) => const Stream<int>.empty()),
        safeToSpendClockProvider.overrideWithValue(() => _now),
        paceClockProvider.overrideWithValue(() => _now),
        goalClockProvider.overrideWithValue(() => _now),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('transaction add, edit, delete and undo refresh safe-to-spend and pace',
      () async {
    final storage = _MemoryStorage(_initialState());
    final container = _container(storage);
    addTearDown(container.dispose);

    expect(
      (await container.read(safeToSpendResultProvider.future)).spentBeforeToday,
      0,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .spentMinorUnits,
      0,
    );

    final notifier = container.read(transactionListNotifierProvider.notifier);
    await notifier.addTransaction(
      type: TxType.expense,
      categoryId: 'food',
      amountMinorUnits: 1000,
      title: 'Groceries',
      date: _yesterday,
      id: 'tx-1',
    );
    expect(
      (await container.read(safeToSpendResultProvider.future)).spentBeforeToday,
      1000,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .spentMinorUnits,
      1000,
    );

    final edited = MoneyTransaction.minorUnits(
      id: 'tx-1',
      title: 'Groceries',
      categoryId: 'food',
      amountMinorUnits: 2500,
      type: TxType.expense,
      date: _yesterday,
    );
    await notifier.updateTransaction(edited);
    expect(
      (await container.read(safeToSpendResultProvider.future)).spentBeforeToday,
      2500,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .spentMinorUnits,
      2500,
    );

    await notifier.deleteTransaction('tx-1');
    expect(
      (await container.read(safeToSpendResultProvider.future)).spentBeforeToday,
      0,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .spentMinorUnits,
      0,
    );

    await notifier.restoreTransaction(edited);
    expect(
      (await container.read(safeToSpendResultProvider.future)).spentBeforeToday,
      2500,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .spentMinorUnits,
      2500,
    );
  });

  test('goal progress follows contribution and transaction undo writes',
      () async {
    final storage = _MemoryStorage(_initialState());
    final container = _container(storage);
    addTearDown(container.dispose);

    expect(
      (await container.read(allGoalProgressProvider.future))
          .single
          .savedPiastres,
      0,
    );

    final contribution =
        await container.read(goalRepositoryProvider).addContribution(
              goalId: 'goal',
              amountPiastres: 1200,
              date: _yesterday,
              transactionId: 'goal-contribution',
            );
    expect(
      (await container.read(allGoalProgressProvider.future))
          .single
          .savedPiastres,
      1200,
    );

    final transactions =
        container.read(transactionListNotifierProvider.notifier);
    await transactions.deleteTransaction(contribution.id);
    expect(
      (await container.read(allGoalProgressProvider.future))
          .single
          .savedPiastres,
      0,
    );

    await transactions.restoreTransaction(contribution);
    expect(
      (await container.read(allGoalProgressProvider.future))
          .single
          .savedPiastres,
      1200,
    );
  });

  test('category limit edits refresh dashboard and saving goal categories',
      () async {
    final storage = _MemoryStorage(_initialState());
    final container = _container(storage);
    addTearDown(container.dispose);

    final beforeSafe = await container.read(safeToSpendResultProvider.future);
    final beforePace = await container.read(paceResultProvider.future);
    expect(beforeSafe.spendablePool, 7000);
    expect(beforePace.categoriesById['food']!.limitMinorUnits, 7000);
    expect(
      (await container.read(savingGoalCategoriesProvider.future))
          .single
          .monthlyLimitMinorUnits,
      3000,
    );

    await container
        .read(categoryListNotifierProvider.notifier)
        .updateCategory(_category('food', 'Food', 9000));
    await container
        .read(categoryListNotifierProvider.notifier)
        .updateCategory(_category('savings', 'Savings Plus', 4500));

    expect(
      (await container.read(safeToSpendResultProvider.future)).spendablePool,
      9000,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .limitMinorUnits,
      9000,
    );
    final savingCategories =
        await container.read(savingGoalCategoriesProvider.future);
    expect(savingCategories.single.monthlyLimitMinorUnits, 4500);
    expect(savingCategories.single.name, 'Savings Plus');
  });

  test('recurring rule writes refresh safe-to-spend and pace', () async {
    final storage = _MemoryStorage(_initialState());
    final container = _container(storage);
    addTearDown(container.dispose);

    final rule = RecurringRule(
      id: 'rent',
      type: TxType.expense,
      amountMinorUnits: 1000,
      categoryId: 'food',
      title: 'Rent',
      frequency: RecurrenceFrequency.monthly,
      startDate: DateTime(2026, 12, 20),
      lastPostedDate: _yesterday,
    );
    await container.read(recurringRulesProvider.notifier).save(rule);

    final safe = await container.read(safeToSpendResultProvider.future);
    final pace = await container.read(paceResultProvider.future);
    expect(safe.upcomingBills.map((bill) => bill.ruleId), ['rent']);
    expect(pace.categoriesById['food']!.fixedBudgetMinorUnits, 1000);

    await container
        .read(recurringRulesProvider.notifier)
        .setPaused('rent', true);
    expect(
      (await container.read(safeToSpendResultProvider.future)).upcomingBills,
      isEmpty,
    );
    expect(
      (await container.read(paceResultProvider.future))
          .categoriesById['food']!
          .fixedBudgetMinorUnits,
      0,
    );
  });

  test('quick setup merge and replace writes refresh saving categories',
      () async {
    final storage = _MemoryStorage(_initialState());
    final container = _container(storage);
    addTearDown(container.dispose);

    final controller = container.read(quickSetupControllerProvider);
    Future<void> applySetup(String categoryName, bool replaceExisting) =>
        controller.completeSetup(
          incomeMinor: 20000,
          planName: 'Updated plan',
          replaceExisting: replaceExisting,
          buckets: [
            {
              'id': 'saving',
              'name': 'Savings',
              'percentage': 100,
              'type': 'saving',
              'categories': [
                {'name': categoryName, 'amountMinor': 20000},
              ],
            },
          ],
        );

    await applySetup('Merged savings', false);
    expect(
      (await container.read(savingGoalCategoriesProvider.future)).single.name,
      'Merged savings',
    );

    await applySetup('Replacement savings', true);
    expect(
      (await container.read(savingGoalCategoriesProvider.future)).single.name,
      'Replacement savings',
    );
  });

  testWidgets('recalculating limits refreshes dashboard values after save',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initial = _initialState();
    final storage = _MemoryStorage(initial.copyWith(
      categories: [
        _category('food', 'Food', 1000),
        _category('savings', 'Savings', 3000),
      ],
    ));
    final container = _container(storage);
    addTearDown(container.dispose);

    expect(
      (await container.read(safeToSpendResultProvider.future)).spendablePool,
      1000,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, child) => TextButton(
                onPressed: () => BudgetPlanManagementDialog.show(context, ref),
                child: const Text('Open budget plan'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open budget plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuickSetupStrings.recalculateLimits));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuickSetupStrings.confirmRecalculate));
    await tester.pumpAndSettle();

    expect(
      (await container.read(safeToSpendResultProvider.future)).spendablePool,
      7000,
    );
  });

  test('backup restore and undo refresh the plan-dependent calculations',
      () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final storage = _MemoryStorage(_initialState());
    final container = ProviderContainer(
      overrides: [
        budgetStorageDataSourceProvider.overrideWithValue(storage),
        sharedPreferencesProvider.overrideWithValue(preferences),
        storageChangesProvider.overrideWith((ref) => const Stream<int>.empty()),
        safeToSpendClockProvider.overrideWithValue(() => _now),
        paceClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    final backup = BackupData(
      version: 5,
      app: 'mizan',
      exportedAt: _now,
      categories: [
        _category('food', 'Food', 15000),
        _category('savings', 'Savings', 3000),
      ],
      transactions: const [],
      settings: {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 10000,
        'currency': 'EGP',
        'plan': _plan(),
        'draft': null,
      },
    );

    final service = container.read(backupServiceProvider);
    await service.restoreBackup(backup);
    expect(
      (await container.read(safeToSpendResultProvider.future)).spendablePool,
      15000,
    );

    await service.undoLastRestore();
    expect(
      (await container.read(safeToSpendResultProvider.future)).spendablePool,
      7000,
    );
  });
}
