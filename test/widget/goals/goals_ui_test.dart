import 'dart:async';

import 'package:budget_glass/app/app_tab.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/core/theme/app_theme.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/domain/repositories/goal_repository.dart';
import 'package:budget_glass/features/goals/data/repositories/goal_repository_impl.dart';
import 'package:budget_glass/features/goals/domain/services/goal_calculator.dart';
import 'package:budget_glass/features/goals/presentation/pages/goal_detail_page.dart';
import 'package:budget_glass/features/goals/presentation/pages/goal_form_page.dart';
import 'package:budget_glass/features/goals/presentation/pages/goals_page.dart';
import 'package:budget_glass/features/goals/presentation/providers/goal_providers.dart';
import 'package:budget_glass/features/goals/presentation/sheets/goal_contribution_sheet.dart';
import 'package:budget_glass/features/goals/presentation/widgets/goal_summary_card.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_amount_parser.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final fixedNow = DateTime(2026, 12, 7, 12);
const savingCategory = BudgetCategory.minorUnits(
  id: 'saving',
  name: 'Savings',
  iconCode: 0xe8e5,
  colorValue: 0xFF45C7A5,
  monthlyLimitMinorUnits: 500000,
);

Goal makeGoal({
  String id = 'goal-1',
  String name = 'Emergency fund',
  int target = 100000,
  DateTime? targetDate,
  bool archived = false,
}) =>
    Goal(
      id: id,
      name: name,
      targetPiastres: target,
      targetDate: targetDate,
      categoryId: 'saving',
      createdAt: DateTime(2026, 12, 1),
      isArchived: archived,
    );

GoalProgress makeProgress(
  Goal goal, {
  int saved = 0,
  DateTime? now,
}) {
  final currentNow = now ?? fixedNow;
  final transactions = saved == 0
      ? <MoneyTransaction>[]
      : [
          MoneyTransaction.minorUnits(
            id: 'contribution-${goal.id}',
            title: goal.name,
            categoryId: 'saving',
            amountMinorUnits: saved,
            type: TxType.expense,
            date: currentNow,
            goalId: goal.id,
          ),
        ];
  return GoalCalculator.calculate(
    goal: goal,
    transactions: transactions,
    now: currentNow,
    resolvedCategoryId: 'saving',
  );
}

class FakeGoalRepository implements GoalRepository {
  FakeGoalRepository([List<Goal>? initial]) : goals = [...?initial];

  final List<Goal> goals;
  final List<MoneyTransaction> transactions = [];
  int contributionCalls = 0;
  String? deletedGoalId;
  String? archivedGoalId;
  bool? archivedValue;
  MoneyTransaction? lastContribution;
  Completer<MoneyTransaction>? contributionCompleter;
  int? createdAmount;

  @override
  Future<List<Goal>> getGoals() async => [...goals];

  @override
  Future<Goal> createGoal({
    required String id,
    required String name,
    required int targetPiastres,
    required DateTime createdAt,
    DateTime? targetDate,
    String? categoryId,
  }) async {
    createdAmount = targetPiastres;
    final goal = Goal(
      id: id,
      name: name,
      targetPiastres: targetPiastres,
      targetDate: targetDate,
      categoryId: categoryId ?? 'saving',
      createdAt: createdAt,
    );
    goals.add(goal);
    return goal;
  }

  @override
  Future<void> updateGoal(Goal goal) async {
    final index = goals.indexWhere((item) => item.id == goal.id);
    if (index >= 0) goals[index] = goal;
  }

  @override
  Future<void> deleteGoal(String id) async {
    deletedGoalId = id;
    goals.removeWhere((goal) => goal.id == id);
    for (var i = 0; i < transactions.length; i++) {
      if (transactions[i].goalId == id) {
        transactions[i] = transactions[i].copyWith(clearGoalId: true);
      }
    }
  }

  @override
  Future<void> setArchived(String id, bool isArchived) async {
    archivedGoalId = id;
    archivedValue = isArchived;
    final index = goals.indexWhere((goal) => goal.id == id);
    if (index >= 0) {
      goals[index] = goals[index].copyWith(isArchived: isArchived);
    }
  }

  @override
  Future<MoneyTransaction> addContribution({
    required String goalId,
    required int amountPiastres,
    required DateTime date,
    String note = '',
    String? transactionId,
  }) async {
    contributionCalls++;
    final goal = goals.firstWhere((item) => item.id == goalId);
    final transaction = MoneyTransaction.minorUnits(
      id: transactionId ?? 'contribution-$contributionCalls',
      title: goal.name,
      categoryId: 'saving',
      amountMinorUnits: amountPiastres,
      type: TxType.expense,
      date: date,
      note: note.isEmpty ? goal.name : note,
      goalId: goalId,
    );
    lastContribution = transaction;
    transactions.insert(0, transaction);
    final completer = contributionCompleter;
    if (completer != null) return completer.future;
    return transaction;
  }
}

class FakeTransactionNotifier extends TransactionListNotifier {
  FakeTransactionNotifier(this.rows, [List<String>? deletedIds])
      : deletedIds = deletedIds ?? <String>[];

  final List<MoneyTransaction> rows;
  final List<String> deletedIds;

  @override
  Future<List<MoneyTransaction>> build() async => rows;

  @override
  Future<bool> deleteTransaction(String id) async {
    deletedIds.add(id);
    state = AsyncData(rows.where((tx) => tx.id != id).toList());
    return true;
  }
}

class FakeCategoryListNotifier extends CategoryListNotifier {
  FakeCategoryListNotifier(this.rows);

  final List<BudgetCategory> rows;

  @override
  Future<List<BudgetCategory>> build() async => rows;
}

class MemoryBudgetStorageBackend implements BudgetStorageBackend {
  String? raw;

  @override
  Future<void> reload() async {}

  @override
  String? getString(String key) =>
      key == SharedPreferencesBudgetDataSource.storageKey ? raw : null;

  @override
  Future<bool> setString(String key, String value) async {
    if (key == SharedPreferencesBudgetDataSource.storageKey) raw = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    if (key == SharedPreferencesBudgetDataSource.storageKey) raw = null;
    return true;
  }
}

Widget testApp(
  Widget child, {
  required FakeGoalRepository repository,
  List<GoalProgress> goals = const [],
  List<BudgetCategory> categories = const [savingCategory],
  FakeTransactionNotifier? transactions,
  DateTime Function()? clock,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      goalRepositoryProvider.overrideWithValue(repository),
      goalClockProvider.overrideWith((ref) => clock ?? () => fixedNow),
      allGoalProgressProvider.overrideWith((ref) async => goals),
      savingGoalCategoriesProvider.overrideWith((ref) async => categories),
      if (transactions != null)
        transactionListNotifierProvider.overrideWith(
          () => FakeTransactionNotifier(
              transactions.rows, transactions.deletedIds),
        ),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(Brightness.light),
      home: child,
    ),
  );
}

final _goalReloadRevisionProvider = StateProvider<int>((ref) => 0);

ProviderContainer _goalReloadContainer({
  required GoalProgress progress,
  required Completer<List<GoalProgress>> pendingGoals,
  Completer<List<BudgetCategory>>? pendingCategories,
}) {
  return ProviderContainer(overrides: [
    allGoalProgressProvider.overrideWith((ref) async {
      final revision = ref.watch(_goalReloadRevisionProvider);
      if (revision == 0) return [progress];
      return pendingGoals.future;
    }),
    savingGoalCategoriesProvider.overrideWith((ref) async {
      final revision = ref.watch(_goalReloadRevisionProvider);
      if (revision == 0) return [savingCategory];
      return pendingCategories?.future ??
          Future.value([savingCategory]);
    }),
    transactionListNotifierProvider.overrideWith(
      () => FakeTransactionNotifier([]),
    ),
  ]);
}

void main() {
  group('Savings goals UI', () {
    testWidgets('goal summary stays visible while progress reloads',
        (tester) async {
      final goal = makeGoal();
      final pending = Completer<List<GoalProgress>>();
      final container = _goalReloadContainer(
        progress: makeProgress(goal),
        pendingGoals: pending,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.buildTheme(Brightness.light),
          home: const Scaffold(
            body: _SummaryHarness(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.goalSummaryTitle), findsOneWidget);

      container.read(_goalReloadRevisionProvider.notifier).state++;
      await tester.pump();
      expect(find.text(AppStrings.goalSummaryTitle), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pending.complete([makeProgress(goal, saved: 2500)]);
      await tester.pumpAndSettle();
    });

    testWidgets('goals page stays visible while progress reloads',
        (tester) async {
      final goal = makeGoal();
      final pending = Completer<List<GoalProgress>>();
      final container = _goalReloadContainer(
        progress: makeProgress(goal),
        pendingGoals: pending,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.buildTheme(Brightness.light),
          home: const Scaffold(
            body: SingleChildScrollView(child: GoalsPage()),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Emergency fund'), findsOneWidget);

      container.read(_goalReloadRevisionProvider.notifier).state++;
      await tester.pump();
      expect(find.text('Emergency fund'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pending.complete([makeProgress(goal, saved: 2500)]);
      await tester.pumpAndSettle();
    });

    testWidgets('goal detail stays visible while progress reloads',
        (tester) async {
      final goal = makeGoal();
      final pending = Completer<List<GoalProgress>>();
      final container = _goalReloadContainer(
        progress: makeProgress(goal),
        pendingGoals: pending,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.buildTheme(Brightness.light),
          home: GoalDetailPage(goalId: goal.id),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Emergency fund'), findsOneWidget);

      container.read(_goalReloadRevisionProvider.notifier).state++;
      await tester.pump();
      expect(find.text('Emergency fund'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pending.complete([makeProgress(goal, saved: 2500)]);
      await tester.pumpAndSettle();
    });

    testWidgets('goal form stays visible while saving categories reload',
        (tester) async {
      final pendingGoals = Completer<List<GoalProgress>>();
      final pendingCategories = Completer<List<BudgetCategory>>();
      final container = _goalReloadContainer(
        progress: makeProgress(makeGoal()),
        pendingGoals: pendingGoals,
        pendingCategories: pendingCategories,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.buildTheme(Brightness.light),
          home: const GoalFormPage(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('goal-name')), findsOneWidget);

      container.read(_goalReloadRevisionProvider.notifier).state++;
      await tester.pump();
      expect(find.byKey(const ValueKey('goal-name')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pendingCategories.complete([savingCategory]);
      pendingGoals.complete([makeProgress(makeGoal())]);
      await tester.pumpAndSettle();
    });

    testWidgets('create form validates name and amount without clearing input',
        (tester) async {
      final repository = FakeGoalRepository();
      await tester.pumpWidget(testApp(
        const GoalFormPage(),
        repository: repository,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name for this goal.'), findsOneWidget);
      expect(find.text('Enter a target amount to continue.'), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('goal-name')), 'Vacation');
      await tester.enterText(
        find.byKey(const ValueKey('goal-target-amount')),
        '1,000,000.01',
      );
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();

      expect(find.text('Vacation'), findsOneWidget);
      expect(find.text('The maximum goal amount is EGP 1,000,000.'),
          findsOneWidget);
      expect(repository.goals, isEmpty);
    });

    testWidgets('new goal date picker does not allow dates before today',
        (tester) async {
      await tester.pumpWidget(testApp(
        const GoalFormPage(),
        repository: FakeGoalRepository(),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Choose date'));
      await tester.pumpAndSettle();
      final picker = tester.widget<CalendarDatePicker>(
        find.byType(CalendarDatePicker),
      );
      expect(picker.firstDate, DateTime(2026, 12, 7));
      expect(picker.lastDate, DateTime(2100));
    });

    testWidgets('edit form keeps existing amount and validates edited name',
        (tester) async {
      final repository = FakeGoalRepository([makeGoal()]);
      await tester.pumpWidget(testApp(
        GoalFormPage(goal: makeGoal()),
        repository: repository,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('goal-name')), '');
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a name for this goal.'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('goal-target-amount')))
            .controller!
            .text,
        '1000',
      );
    });

    testWidgets('form reuses Quick Add parser for Arabic digits and separators',
        (tester) async {
      final repository = FakeGoalRepository();
      await tester.pumpWidget(testApp(
        const GoalFormPage(),
        repository: repository,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('goal-name')), 'Travel');
      await tester.enterText(
        find.byKey(const ValueKey('goal-target-amount')),
        '١٬٢٣٤٫٥٦',
      );
      await tester.tap(find.text('Save goal'));
      await tester.pumpAndSettle();

      expect(QuickAddAmountParser.parse('١٬٢٣٤٫٥٦'), 123456);
      expect(repository.createdAmount, 123456);
    });

    testWidgets(
        'empty list offers create action and archived goals are collapsed',
        (tester) async {
      final archived = makeProgress(makeGoal(
        id: 'archived',
        name: 'Old laptop',
        archived: true,
      ));
      await tester.pumpWidget(testApp(
        const Scaffold(body: SingleChildScrollView(child: GoalsPage())),
        repository: FakeGoalRepository([archived.goal]),
        goals: [archived],
      ));
      await tester.pumpAndSettle();

      expect(find.text('Start with a goal'), findsOneWidget);
      expect(find.text('Create goal'), findsNWidgets(2));
      expect(find.text('Old laptop'), findsNothing);
      await tester.tap(find.text('Archived goal (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Old laptop'), findsOneWidget);
    });

    testWidgets('list displays all four goal statuses with text and icons',
        (tester) async {
      final onTrack = makeProgress(
          makeGoal(
              id: 'on',
              name: 'Emergency fund',
              targetDate: DateTime(2027, 1, 31)),
          saved: 50000);
      final behind = makeProgress(makeGoal(
          id: 'behind', name: 'New laptop', targetDate: DateTime(2027, 1, 31)));
      final overdue = makeProgress(makeGoal(
          id: 'late', name: 'Car repair', targetDate: DateTime(2026, 12, 6)));
      final completed = makeProgress(
          makeGoal(id: 'done', name: 'Weekend trip', target: 1000),
          saved: 1000);
      await tester.pumpWidget(testApp(
        const Scaffold(body: SingleChildScrollView(child: GoalsPage())),
        repository: FakeGoalRepository(),
        goals: [onTrack, behind, overdue, completed],
      ));
      await tester.pumpAndSettle();

      expect(find.text('On track'), findsOneWidget);
      expect(find.text('Behind'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Goal reached'), findsOneWidget);
    });

    testWidgets('create form explains missing saving bucket and links to plan',
        (tester) async {
      await tester.pumpWidget(testApp(
        const GoalFormPage(),
        repository: FakeGoalRepository(),
        categories: const [],
      ));
      await tester.pumpAndSettle();

      expect(find.text('Set up a savings bucket first'), findsOneWidget);
      expect(find.text('Open budget plan'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-name')), findsNothing);
    });

    testWidgets('contribution sheet guards rapid double submission',
        (tester) async {
      final goal = makeGoal(target: 100000, targetDate: DateTime(2027, 1, 31));
      final progress = makeProgress(goal);
      final repository = FakeGoalRepository([goal])
        ..contributionCompleter = Completer<MoneyTransaction>();
      await tester.pumpWidget(testApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => GoalContributionSheet.show(context, progress),
              child: const Text('Open contribution'),
            ),
          ),
        ),
        repository: repository,
      ));
      await tester.tap(find.text('Open contribution'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('goal-contribution-amount')),
        '25.00',
      );
      final save = find.text('Save contribution');
      await tester.tap(save);
      await tester.tap(save);
      expect(repository.contributionCalls, 1);
      repository.contributionCompleter!.complete(repository.lastContribution!);
      await tester.pumpAndSettle();
      expect(find.text('Save contribution'), findsNothing);
      expect(repository.transactions, hasLength(1));
    });

    testWidgets('detail shows contribution and Undo removes exactly that ID',
        (tester) async {
      final goal = makeGoal(targetDate: DateTime(2027, 1, 31));
      final repository = FakeGoalRepository([goal]);
      final transactionNotifier = FakeTransactionNotifier([]);
      final progress = makeProgress(goal);
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: repository,
        goals: [progress],
        transactions: transactionNotifier,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add contribution'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('goal-contribution-amount')),
        '12.50',
      );
      await tester.tap(find.text('Save contribution'));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(transactionNotifier.deletedIds, [repository.lastContribution!.id]);
    });

    testWidgets('delete confirmation explains contributions are detached',
        (tester) async {
      final goal = makeGoal();
      final repository = FakeGoalRepository([goal]);
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: repository,
        goals: [makeProgress(goal)],
        transactions: FakeTransactionNotifier([]),
      ));
      repository.transactions.add(MoneyTransaction.minorUnits(
        id: 'kept-contribution',
        title: goal.name,
        categoryId: 'saving',
        amountMinorUnits: 2500,
        type: TxType.expense,
        date: fixedNow,
        goalId: goal.id,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'Its contributions will stay as normal savings transactions. They will only be detached from this goal.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(repository.deletedGoalId, goal.id);
      expect(repository.transactions.single.goalId, isNull);
    });

    testWidgets('archive and unarchive use repository lifecycle action',
        (tester) async {
      final goal = makeGoal();
      final repository = FakeGoalRepository([goal]);
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: repository,
        goals: [makeProgress(goal)],
        transactions: FakeTransactionNotifier([]),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(repository.archivedGoalId, goal.id);
      expect(repository.archivedValue, isTrue);
    });

    testWidgets('archived goal can be unarchived', (tester) async {
      final goal = makeGoal(archived: true);
      final repository = FakeGoalRepository([goal]);
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: repository,
        goals: [makeProgress(goal)],
        transactions: FakeTransactionNotifier([]),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unarchive'));
      await tester.pumpAndSettle();
      expect(repository.archivedGoalId, goal.id);
      expect(repository.archivedValue, isFalse);
    });

    testWidgets(
        'dashboard summary is absent without active goals and shown with one',
        (tester) async {
      final goal = makeProgress(makeGoal());
      await tester.pumpWidget(testApp(
        const _SummaryHarness(),
        repository: FakeGoalRepository(),
        goals: const [],
      ));
      await tester.pumpAndSettle();
      expect(find.text('Your goals'), findsNothing);

      await tester.pumpWidget(testApp(
        const _SummaryHarness(),
        repository: FakeGoalRepository(),
        goals: [goal],
      ));
      await tester.pumpAndSettle();
      expect(find.text('Your goals'), findsOneWidget);
      expect(find.text('1 active goal'), findsOneWidget);
    });

    testWidgets(
        'goal name accepts one and forty characters and rejects forty-one, empty, and whitespace',
        (tester) async {
      Future<void> submitName(String name, {required bool accepted}) async {
        final repository = FakeGoalRepository();
        await tester.pumpWidget(testApp(
          const GoalFormPage(),
          repository: repository,
        ));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('goal-name')), name);
        await tester.enterText(
          find.byKey(const ValueKey('goal-target-amount')),
          '1',
        );
        await tester.tap(find.text(AppStrings.goalSave));
        await tester.pumpAndSettle();
        expect(repository.goals.isNotEmpty, accepted,
            reason: 'name length ${name.length}');
        if (!accepted) {
          expect(
            find.text(name.trim().isEmpty
                ? AppStrings.goalNameRequired
                : AppStrings.goalNameTooLong),
            findsOneWidget,
          );
        }
      }

      await submitName('A', accepted: true);
      await submitName(List.filled(40, 'A').join(), accepted: true);
      await submitName(List.filled(41, 'A').join(), accepted: false);
      await submitName('', accepted: false);
      await submitName('   ', accepted: false);
    });

    test(
        'amount parser accepts grouped and two-decimal values and rejects invalid boundaries',
        () {
      expect(QuickAddAmountParser.parse('1,500'), 150000);
      expect(QuickAddAmountParser.parse('12.34'), 1234);
      expect(QuickAddAmountParser.parse('1,000,000.00'), 100000000);
      expect(() => QuickAddAmountParser.parse('12.345'), throwsFormatException);
      expect(() => QuickAddAmountParser.parse('0'), throwsFormatException);
      expect(() => QuickAddAmountParser.parse('-1'), throwsFormatException);
      expect(() => QuickAddAmountParser.parse('1,000,000.01'),
          throwsFormatException);
    });

    testWidgets(
        'submitting a newly past target date shows inline error and saves nothing',
        (tester) async {
      var clock = fixedNow;
      final repository = FakeGoalRepository();
      await tester.pumpWidget(testApp(
        const GoalFormPage(),
        repository: repository,
        clock: () => clock,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.goalChooseDate));
      await tester.pumpAndSettle();
      final calendar = tester.widget<CalendarDatePicker>(
        find.byType(CalendarDatePicker),
      );
      calendar.onDateChanged(DateTime(2026, 12, 8));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      clock = DateTime(2026, 12, 9, 12);
      await tester.enterText(find.byKey(const ValueKey('goal-name')), 'Trip');
      await tester.enterText(
        find.byKey(const ValueKey('goal-target-amount')),
        '100',
      );
      await tester.tap(find.text(AppStrings.goalSave));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.goalDateMustBeTodayOrLater), findsOneWidget);
      expect(repository.goals, isEmpty);
    });

    testWidgets(
        'contribution sheet suggested chip prefills amount, defaults to today, and saves optional note',
        (tester) async {
      final goal = makeGoal(
        target: 1200000,
        targetDate: DateTime(2027, 3, 31),
      );
      final progress = makeProgress(goal);
      final repository = FakeGoalRepository([goal]);
      MoneyTransaction? result;
      await tester.pumpWidget(testApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await GoalContributionSheet.show(context, progress);
              },
              child: const Text('Open contribution'),
            ),
          ),
        ),
        repository: repository,
      ));
      await tester.tap(find.text('Open contribution'));
      await tester.pumpAndSettle();

      final amountField = tester.widget<TextField>(
        find.byKey(const ValueKey('goal-contribution-amount')),
      );
      expect(amountField.controller!.text, '3000');
      expect(
        find.text(AppStrings.goalContributionDate(
          DateFormat.yMMMd().format(fixedNow),
        )),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('goal-contribution-amount')),
        '',
      );
      await tester.tap(find.byType(ActionChip));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('goal-contribution-amount')),
            )
            .controller!
            .text,
        '3000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('goal-contribution-note')),
        'Monthly saving',
      );
      await tester.tap(find.text(AppStrings.goalSaveContribution));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(repository.lastContribution!.amountMinorUnits, 300000);
      expect(repository.lastContribution!.date, DateTime(2026, 12, 7));
      expect(repository.lastContribution!.note, 'Monthly saving');
    });

    testWidgets('goal contributions are displayed newest first',
        (tester) async {
      final goal = makeGoal();
      final older = MoneyTransaction.minorUnits(
        id: 'older',
        title: goal.name,
        categoryId: 'saving',
        amountMinorUnits: 1000,
        type: TxType.expense,
        date: DateTime(2026, 12, 5),
        note: 'Older contribution',
        goalId: goal.id,
      );
      final newer = MoneyTransaction.minorUnits(
        id: 'newer',
        title: goal.name,
        categoryId: 'saving',
        amountMinorUnits: 2000,
        type: TxType.expense,
        date: DateTime(2026, 12, 6),
        note: 'Newest contribution',
        goalId: goal.id,
      );
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: FakeGoalRepository([goal]),
        goals: [makeProgress(goal)],
        transactions: FakeTransactionNotifier([older, newer]),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Newest contribution'), findsOneWidget);
      expect(find.text('Older contribution'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Newest contribution')).dy,
        lessThan(tester.getTopLeft(find.text('Older contribution')).dy),
      );
    });

    testWidgets('contribution Undo expires after five seconds', (tester) async {
      final goal = makeGoal(targetDate: DateTime(2027, 1, 31));
      final repository = FakeGoalRepository([goal]);
      final notifier = FakeTransactionNotifier([]);
      await tester.pumpWidget(testApp(
        GoalDetailPage(goalId: goal.id),
        repository: repository,
        goals: [makeProgress(goal)],
        transactions: notifier,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.goalAddContributionAction));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('goal-contribution-amount')),
        '12.50',
      );
      await tester.tap(find.text(AppStrings.goalSaveContribution));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.quickAddUndo), findsOneWidget);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5, milliseconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.quickAddUndo), findsNothing);
      expect(notifier.deletedIds, isEmpty);
      expect(repository.transactions, hasLength(1));
    });

    test(
        'real goal repository deletion detaches contribution without changing transaction data',
        () async {
      final backend = MemoryBudgetStorageBackend();
      final storage = SharedPreferencesBudgetDataSource.withBackend(backend);
      final goal = makeGoal();
      final date = DateTime(2026, 12, 3, 9, 30);
      final contribution = MoneyTransaction.minorUnits(
        id: 'real-repository-contribution',
        title: goal.name,
        categoryId: 'saving',
        amountMinorUnits: 12345,
        type: TxType.expense,
        date: date,
        note: 'Preserve this contribution',
        goalId: goal.id,
      );
      await storage.saveState(BudgetStoredState(
        categories: const [savingCategory],
        transactions: [contribution],
        goals: [goal],
        settings: const {
          'setupCompleted': true,
          'setupStep': 'finish',
          'monthlyIncomeMinor': 0,
          'currency': 'EGP',
          'plan': null,
          'draft': null,
          'lastBackupExportedAt': null,
        },
      ));

      await GoalRepositoryImpl(storage).deleteGoal(goal.id);
      final persisted = await storage.loadState();
      expect(persisted.goals, isEmpty);
      expect(persisted.transactions, hasLength(1));
      final detached = persisted.transactions.single;
      expect(detached.amountMinorUnits, contribution.amountMinorUnits);
      expect(detached.categoryId, contribution.categoryId);
      expect(detached.type, contribution.type);
      expect(detached.date, contribution.date);
      expect(detached.note, contribution.note);
      expect(detached.goalId, isNull);
    });

    testWidgets(
        'real DashboardPage hides goals without active goals and navigates with AppTab',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final goal = makeProgress(makeGoal());
      AppTab? selectedTab;

      Future<void> pumpDashboard(List<GoalProgress> goals) async {
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            categoryListNotifierProvider.overrideWith(
              () => FakeCategoryListNotifier([savingCategory]),
            ),
            transactionListNotifierProvider.overrideWith(
              () => FakeTransactionNotifier([]),
            ),
            goalClockProvider.overrideWith((ref) => () => fixedNow),
            allGoalProgressProvider.overrideWith((ref) async => goals),
            savingGoalCategoriesProvider.overrideWith(
              (ref) async => [savingCategory],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(Brightness.light),
            home: Scaffold(
              body: SingleChildScrollView(
                child: DashboardPage(
                  dark: false,
                  onNavigateToTab: (tab) => selectedTab = tab,
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
      }

      await pumpDashboard([]);
      expect(find.text(AppStrings.goalSummaryTitle), findsNothing);
      await pumpDashboard([goal]);
      expect(find.text(AppStrings.goalSummaryTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.goalSummaryTitle));
      expect(selectedTab, AppTab.goals);
    });
  });
}

class _SummaryHarness extends ConsumerWidget {
  const _SummaryHarness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: GoalSummaryCard(onOpenGoals: () {}),
      ),
    );
  }
}
