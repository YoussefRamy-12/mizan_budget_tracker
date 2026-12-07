import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/goals/data/repositories/goal_repository_impl.dart';
import 'package:budget_glass/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/domain/services/goal_calculator.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late SharedPreferencesBudgetDataSource storage;
  late GoalRepositoryImpl repository;

  const saveA = BudgetCategory.minorUnits(
    id: 'save-a',
    name: 'Savings A',
    iconCode: 1,
    colorValue: 1,
    monthlyLimitMinorUnits: 0,
  );
  const saveB = BudgetCategory.minorUnits(
    id: 'save-b',
    name: 'Savings B',
    iconCode: 2,
    colorValue: 2,
    monthlyLimitMinorUnits: 0,
  );
  const plan = {
    'name': 'Test plan',
    'buckets': [
      {
        'id': 'saving',
        'name': 'Saving',
        'type': 'saving',
        'percentage': 100,
        'categoryIds': ['save-a', 'save-b']
      },
    ],
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = SharedPreferencesBudgetDataSource(prefs);
    repository = GoalRepositoryImpl(storage);
    final initial = await storage.loadState();
    await storage.saveState(initial.copyWith(
      categories: const [saveA, saveB],
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 100000,
        'currency': 'EGP',
        'plan': plan,
        'draft': null,
      },
    ));
  });

  test('creates goals with the first saving category by default', () async {
    final created = await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    expect(created.categoryId, 'save-a');
    expect((await repository.getGoals()).single.id, 'g1');
  });

  test('updates goal metadata through a fresh read', () async {
    final created = await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    await repository.updateGoal(created.copyWith(
      name: 'Home reserve',
      targetPiastres: 150000,
      targetDate: DateTime(2027, 12, 31),
    ));
    final updated = (await storage.loadState()).goals.single;
    expect(updated.name, 'Home reserve');
    expect(updated.targetPiastres, 150000);
    expect(updated.targetDate, DateTime(2027, 12, 31));
  });

  test('deleting a linked transaction reduces derived progress automatically',
      () async {
    final created = await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    await repository.addContribution(
      goalId: 'g1',
      amountPiastres: 2500,
      date: DateTime(2026, 12, 2),
      transactionId: 'contribution-1',
    );
    final transactionRepository = TransactionRepositoryImpl(storage);
    await transactionRepository.deleteTransaction('contribution-1');
    final state = await storage.loadState();
    final progress = GoalCalculator.calculate(
      goal: created,
      transactions: state.transactions,
      now: DateTime(2026, 12, 3),
      resolvedCategoryId: 'save-a',
    );
    expect(progress.savedPiastres, 0);
    expect(progress.remainingPiastres, 100000);
  });

  test('contribution creates a normal saving expense linked to the goal',
      () async {
    final created = await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    final tx = await repository.addContribution(
      goalId: created.id,
      amountPiastres: 2500,
      date: DateTime(2026, 12, 2),
      note: 'Monthly deposit',
      transactionId: 'contribution-1',
    );
    expect(tx.type, TxType.expense);
    expect(tx.categoryId, 'save-a');
    expect(tx.goalId, 'g1');
    expect(tx.note, 'Monthly deposit');
    final state = await storage.loadState();
    final progress = GoalCalculator.calculate(
      goal: created,
      transactions: state.transactions,
      now: DateTime(2026, 12, 3),
      resolvedCategoryId: 'save-a',
    );
    expect(progress.savedPiastres, 2500);
    expect(progress.contributedThisMonth, 2500);
  });

  test('deleting goal detaches transactions without deleting them', () async {
    await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    await repository.addContribution(
      goalId: 'g1',
      amountPiastres: 1000,
      date: DateTime(2026, 12, 2),
      transactionId: 'tx-1',
    );
    await repository.deleteGoal('g1');
    final state = await storage.loadState();
    expect(state.goals, isEmpty);
    expect(state.transactions, hasLength(1));
    expect(state.transactions.single.id, 'tx-1');
    expect(state.transactions.single.goalId, isNull);
  });

  test('archive and unarchive do not touch linked transactions', () async {
    await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    await repository.addContribution(
      goalId: 'g1',
      amountPiastres: 1000,
      date: DateTime(2026, 12, 2),
      transactionId: 'tx-1',
    );
    await repository.setArchived('g1', true);
    expect((await storage.loadState()).transactions.single.goalId, 'g1');
    expect((await repository.getGoals()).single.isArchived, isTrue);
    await repository.setArchived('g1', false);
    expect((await repository.getGoals()).single.isArchived, isFalse);
  });

  test('deleted category falls back to first remaining saving category',
      () async {
    final created = await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    final state = await storage.loadState();
    await storage.saveState(state.copyWith(
      categories: const [saveB],
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 100000,
        'currency': 'EGP',
        'plan': {
          'name': 'Test plan',
          'buckets': [
            {
              'id': 'saving',
              'name': 'Saving',
              'type': 'saving',
              'percentage': 100,
              'categoryIds': ['save-b']
            },
          ],
        },
        'draft': null,
      },
    ));
    final resolved = (await repository.getGoals()).single;
    expect(created.categoryId, 'save-a');
    expect(resolved.categoryId, 'save-b');
  });

  test('goal cannot receive contributions when no saving category remains',
      () async {
    await repository.createGoal(
      id: 'g1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    final state = await storage.loadState();
    await storage.saveState(state.copyWith(
      categories: const [saveA],
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 100000,
        'currency': 'EGP',
        'plan': {
          'name': 'Spending only',
          'buckets': [
            {
              'id': 'spending',
              'name': 'Spending',
              'type': 'spending',
              'percentage': 100,
              'categoryIds': ['save-a']
            },
          ],
        },
        'draft': null,
      },
    ));
    await expectLater(
      repository.addContribution(
        goalId: 'g1',
        amountPiastres: 1000,
        date: DateTime(2026, 12, 2),
        transactionId: 'tx-no-category',
      ),
      throwsStateError,
    );
  });
}
