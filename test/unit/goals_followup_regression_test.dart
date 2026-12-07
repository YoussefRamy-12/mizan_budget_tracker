import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/core/money/money_units.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/goals/data/repositories/goal_repository_impl.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/domain/services/goal_calculator.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/csv_exporter.dart';

Map<String, dynamic> _v4Payload() => {
      'schemaVersion': 4,
      'categories': [
        {
          'id': 'savings',
          'name': 'Savings',
          'iconCode': 1,
          'colorValue': 1,
          'monthlyLimit': 0
        },
      ],
      'transactions': [
        {
          'id': 'tx-1',
          'title': 'Transfer',
          'categoryId': 'savings',
          'amount': 2500,
          'type': 'expense',
          'date': '2026-12-01T00:00:00.000',
          'note': 'preserve me',
        },
      ],
      'recurringRules': <dynamic>[],
      'settings': {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 150000,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
        'lastBackupExportedAt': null,
      },
    };

class _RecordingBackend implements BudgetStorageBackend {
  _RecordingBackend(Map<String, String> initial)
      : values = Map<String, String>.from(initial);

  final Map<String, String> values;
  final List<String> operations = [];
  String? throwOnWriteKey;
  String? returnFalseOnWriteKey;
  Object? writeError;

  @override
  Future<void> reload() async => operations.add('reload');

  @override
  String? getString(String key) {
    operations.add('read:$key');
    return values[key];
  }

  @override
  Future<bool> setString(String key, String value) async {
    operations.add('write:$key');
    if (key == throwOnWriteKey) {
      throw writeError ?? StateError('injected write failure');
    }
    if (key == returnFalseOnWriteKey) return false;
    values[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    operations.add('remove:$key');
    values.remove(key);
    return true;
  }
}

const _savingsCategory = BudgetCategory.minorUnits(
  id: 'savings',
  name: 'Savings',
  iconCode: 1,
  colorValue: 1,
  monthlyLimitMinorUnits: 0,
);

final _savingSettings = <String, dynamic>{
  'setupCompleted': true,
  'setupStep': 'finish',
  'monthlyIncomeMinor': 100000,
  'currency': 'EGP',
  'plan': {
    'name': 'Plan',
    'buckets': [
      {
        'id': 'saving',
        'name': 'Saving',
        'type': 'saving',
        'percentage': 100,
        'categoryIds': ['savings'],
      },
    ],
  },
  'draft': null,
};

Goal _goal({
  String name = 'Emergency fund',
  int target = 100000,
  DateTime? targetDate,
}) =>
    Goal(
      id: 'goal-1',
      name: name,
      targetPiastres: target,
      targetDate: targetDate,
      categoryId: 'savings',
      createdAt: DateTime(2026, 1, 1),
    );

class _MemoryStorage implements BudgetStorageDataSource {
  _MemoryStorage(this.state, {this.writeError});

  BudgetStoredState state;
  Object? writeError;

  @override
  Future<BudgetStoredState> loadState() async => state;

  @override
  Future<void> saveState(BudgetStoredState next) async {
    if (writeError != null) throw writeError!;
    state = next;
  }
}

BudgetStoredState _repositoryState({List<Goal> goals = const []}) =>
    BudgetStoredState(
      categories: const [_savingsCategory],
      transactions: const [],
      goals: goals,
      settings: _savingSettings,
    );

Map<String, dynamic> _backup({
  required Map<String, dynamic> goal,
  List<Map<String, dynamic>> transactions = const [],
}) =>
    {
      'version': 5,
      'app': 'mizan',
      'exportedAt': '2026-12-07T10:00:00.000',
      'data': {
        'categories': [_savingsCategory.toJson()],
        'transactions': transactions,
        'recurringRules': [],
        'goals': [goal],
        'settings': {
          'setupCompleted': true,
          'setupStep': 'finish',
          'monthlyIncomeMinor': 0,
          'currency': 'EGP',
          'plan': null,
          'draft': null,
        },
      },
    };

const storageKeyForTest = SharedPreferencesBudgetDataSource.storageKey;\n\nvoid main() {
  group('v4 to v5 migration failure injection', () {
    const storageKey = SharedPreferencesBudgetDataSource.storageKey;
    const snapshotKey = SharedPreferencesBudgetDataSource.preV5SnapshotKey;

    test('snapshot write is recorded before upgraded payload write', () async {
      final original = jsonEncode(_v4Payload());
      final backend = _RecordingBackend({storageKey: original});
      final storage = SharedPreferencesBudgetDataSource.withBackend(backend);
      await storage.loadState();

      final snapshotWrite = backend.operations.indexOf('write:$snapshotKey');
      final payloadWrite = backend.operations.indexOf('write:$storageKey');
      expect(snapshotWrite, greaterThanOrEqualTo(0));
      expect(payloadWrite, greaterThan(snapshotWrite));
      expect(backend.values[snapshotKey], original);
      expect(jsonDecode(backend.values[storageKey]!)['schemaVersion'], 5);
    });

    test(
        'thrown snapshot failure preserves original and returns an error state',
        () async {
      final original = jsonEncode(_v4Payload());
      final backend = _RecordingBackend({storageKey: original})
        ..throwOnWriteKey = snapshotKey;
      final storage = SharedPreferencesBudgetDataSource.withBackend(backend);

      await expectLater(
        storage.loadState(),
        throwsA(isA<StorageFailure>().having(
          (failure) => failure.message,
          'message',
          allOf(
              contains('snapshot'), contains('original data was not changed')),
        )),
      );
      expect(backend.values[storageKey], original);
      expect(backend.values.containsKey(snapshotKey), isFalse);
      expect(backend.operations, isNot(contains('write:$storageKey')));
    });

    test('false snapshot write preserves original and returns an error state',
        () async {
      final original = jsonEncode(_v4Payload());
      final backend = _RecordingBackend({storageKey: original})
        ..returnFalseOnWriteKey = snapshotKey;
      final storage = SharedPreferencesBudgetDataSource.withBackend(backend);

      await expectLater(
        storage.loadState(),
        throwsA(isA<StorageFailure>().having(
          (failure) => failure.message,
          'message',
          contains('Migration was not applied'),
        )),
      );
      expect(backend.values[storageKey], original);
      expect(backend.values.containsKey(snapshotKey), isFalse);
      expect(backend.operations, isNot(contains('write:$storageKey')));
    });

    for (final mode in ['throw', 'false']) {
      test('payload write $mode retries without duplicating snapshot',
          () async {
        final original = jsonEncode(_v4Payload());
        final backend = _RecordingBackend({storageKey: original});
        if (mode == 'throw') {
          backend.throwOnWriteKey = storageKey;
        } else {
          backend.returnFalseOnWriteKey = storageKey;
        }
        final storage = SharedPreferencesBudgetDataSource.withBackend(backend);

        await expectLater(storage.loadState(), throwsA(isA<StorageFailure>()));
        expect(backend.values[storageKey], original);
        expect(backend.values[snapshotKey], original);
        expect(backend.operations.where((op) => op == 'write:$snapshotKey'),
            hasLength(1));

        backend.throwOnWriteKey = null;
        backend.returnFalseOnWriteKey = null;
        final migrated = await storage.loadState();
        expect(migrated.goals, isEmpty);
        expect(jsonDecode(backend.values[storageKey]!)['schemaVersion'], 5);
        expect(backend.values[snapshotKey], original);
        expect(backend.operations.where((op) => op == 'write:$snapshotKey'),
            hasLength(1));
      });
    }

    test(
        'browser quota exception during snapshot says storage is full and unchanged',
        () async {
      final original = jsonEncode(_v4Payload());
      final backend = _RecordingBackend({storageKey: original})
        ..throwOnWriteKey = snapshotKey
        ..writeError =
            StateError('QuotaExceededError: The quota has been exceeded.');
      final storage = SharedPreferencesBudgetDataSource.withBackend(backend);

      await expectLater(
        storage.loadState(),
        throwsA(isA<StorageFailure>().having(
          (failure) => failure.message,
          'message',
          allOf(contains('storage is full'), contains('Nothing was changed')),
        )),
      );
      expect(backend.values[storageKey], original);
      expect(backend.values.containsKey(snapshotKey), isFalse);
      expect(backend.operations, isNot(contains('write:$storageKey')));
    });
  });

  test('snapshot failure becomes a readable provider error state', () async {
    final original = jsonEncode(_v4Payload());
    final backend = _RecordingBackend({storageKeyForTest: original})
      ..throwOnWriteKey = SharedPreferencesBudgetDataSource.preV5SnapshotKey;
    final storage = SharedPreferencesBudgetDataSource.withBackend(backend);
    final container = ProviderContainer(
      overrides: [
        budgetStorageDataSourceProvider.overrideWithValue(storage),
        storageChangesProvider.overrideWith(
          (ref) => const Stream<int>.empty(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(categoryListNotifierProvider.future),
      throwsA(isA<StorageFailure>().having(
        (failure) => failure.message,
        'message',
        contains('original data was not changed'),
      )),
    );
    final providerState = container.read(categoryListNotifierProvider);
    expect(providerState.hasError, isTrue);
    expect(providerState.error, isA<StorageFailure>());
    expect(
      providerState.error.toString(),
      contains('original data was not changed'),
    );
  });

  group('goal validation boundaries on backup import', () {
    final validGoal = _goal().toJson();

    test('rejects empty and whitespace-only names', () {
      for (final name in ['', '   ', '\t  \n']) {
        final invalid = {...validGoal, 'name': name};
        expect(
          () =>
              BackupParser.parseAndValidate(jsonEncode(_backup(goal: invalid))),
          throwsA(isA<ValidationFailure>()),
          reason: 'name "$name" must be rejected',
        );
      }
    });

    test('accepts 40-character name and rejects 41 characters', () {
      final forty = {...validGoal, 'name': 'x' * 40};
      expect(
        BackupParser.parseAndValidate(jsonEncode(_backup(goal: forty)))
            .goals
            .single
            .name,
        'x' * 40,
      );
      final fortyOne = {...validGoal, 'name': 'x' * 41};
      expect(
        () =>
            BackupParser.parseAndValidate(jsonEncode(_backup(goal: fortyOne))),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('rejects a non-integer imported target', () {
      final invalid = {...validGoal, 'targetPiastres': 1000.5};
      expect(
        () => BackupParser.parseAndValidate(jsonEncode(_backup(goal: invalid))),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('rejects goal-linked income transaction on import', () {
      final income = MoneyTransaction.minorUnits(
        id: 'income-linked',
        title: 'Income',
        categoryId: 'income',
        amountMinorUnits: 1000,
        type: TxType.income,
        date: DateTime(2026, 12, 1),
        goalId: 'goal-1',
      );
      expect(
        () => BackupParser.parseAndValidate(jsonEncode(
          _backup(goal: validGoal, transactions: [income.toJson()]),
        )),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('accepts exact money ceiling and rejects one piastre above', () {
      final atCeiling = {
        ...validGoal,
        'targetPiastres': MoneyUnits.maximumSafeMinorUnits
      };
      expect(
        BackupParser.parseAndValidate(jsonEncode(_backup(goal: atCeiling)))
            .goals
            .single
            .targetPiastres,
        MoneyUnits.maximumSafeMinorUnits,
      );
      final above = {
        ...validGoal,
        'targetPiastres': MoneyUnits.maximumSafeMinorUnits + 1
      };
      expect(
        () => BackupParser.parseAndValidate(jsonEncode(_backup(goal: above))),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  test('CSV row for unlinked transaction has an empty goal cell', () {
    final tx = MoneyTransaction.minorUnits(
      id: 'unlinked',
      title: 'Lunch',
      categoryId: 'savings',
      amountMinorUnits: 250,
      type: TxType.expense,
      date: DateTime(2026, 12, 7),
    );
    final result = CsvExporter.exportTransactions(
      transactions: [tx],
      categories: const [_savingsCategory],
      now: DateTime(2026, 12, 7),
    );
    expect(result.content!.split('\r\n')[1],
        '2026-12-07,expense,2.50,Savings,,no,');
  });

  group('goal repository storage error propagation', () {
    final goal = _goal();
    final failure = StateError('injected storage failure');

    test('create propagates storage failure', () async {
      final repository = GoalRepositoryImpl(
        _MemoryStorage(_repositoryState(), writeError: failure),
      );
      await expectLater(
        repository.createGoal(
          id: 'new-goal',
          name: 'New goal',
          targetPiastres: 50000,
          createdAt: DateTime(2026, 12, 7),
        ),
        throwsA(same(failure)),
      );
    });

    test('update propagates storage failure', () async {
      final repository = GoalRepositoryImpl(
        _MemoryStorage(_repositoryState(goals: [goal]), writeError: failure),
      );
      await expectLater(
        repository.updateGoal(goal.copyWith(name: 'Updated')),
        throwsA(same(failure)),
      );
    });

    test('delete propagates storage failure', () async {
      final repository = GoalRepositoryImpl(
        _MemoryStorage(_repositoryState(goals: [goal]), writeError: failure),
      );
      await expectLater(repository.deleteGoal(goal.id), throwsA(same(failure)));
    });

    test('archive propagates storage failure', () async {
      final repository = GoalRepositoryImpl(
        _MemoryStorage(_repositoryState(goals: [goal]), writeError: failure),
      );
      await expectLater(
        repository.setArchived(goal.id, true),
        throwsA(same(failure)),
      );
    });

    test('contribute propagates storage failure', () async {
      final repository = GoalRepositoryImpl(
        _MemoryStorage(_repositoryState(goals: [goal]), writeError: failure),
      );
      await expectLater(
        repository.addContribution(
          goalId: goal.id,
          amountPiastres: 100,
          date: DateTime(2026, 12, 7),
        ),
        throwsA(same(failure)),
      );
    });
  });

  test('contribution without a note stores the goal name only', () async {
    final storage = _MemoryStorage(_repositoryState());
    final repository = GoalRepositoryImpl(storage);
    await repository.createGoal(
      id: 'goal-1',
      name: 'Emergency fund',
      targetPiastres: 100000,
      createdAt: DateTime(2026, 12, 1),
    );
    final contribution = await repository.addContribution(
      goalId: 'goal-1',
      amountPiastres: 500,
      date: DateTime(2026, 12, 7),
    );
    expect(contribution.note, 'Emergency fund');
  });

  group('calculator hand checks for 100,000 piastres remaining', () {
    final today = DateTime(2026, 12, 7);

    test('2026-12-31 => 1 month, 100000 piastres', () {
      final result = GoalCalculator.calculate(
        goal: _goal(target: 100000, targetDate: DateTime(2026, 12, 31)),
        transactions: const [],
        now: today,
      );
      expect(result.remainingPiastres, 100000);
      expect(result.monthsLeft, 1);
      expect(result.suggestedMonthlyPiastres, 100000);
    });

    test('2027-02-15 => 3 months, 33334 piastres', () {
      final result = GoalCalculator.calculate(
        goal: _goal(target: 100000, targetDate: DateTime(2027, 2, 15)),
        transactions: const [],
        now: today,
      );
      expect(result.remainingPiastres, 100000);
      expect(result.monthsLeft, 3);
      expect(result.suggestedMonthlyPiastres, 33334);
    });

    test('2027-12-07 => 13 months, 7693 piastres', () {
      final result = GoalCalculator.calculate(
        goal: _goal(target: 100000, targetDate: DateTime(2027, 12, 7)),
        transactions: const [],
        now: today,
      );
      expect(result.remainingPiastres, 100000);
      expect(result.monthsLeft, 13);
      expect(result.suggestedMonthlyPiastres, 7693);
    });

    test('incomplete goal with target date before today is overdue', () {
      final result = GoalCalculator.calculate(
        goal: _goal(target: 100000, targetDate: DateTime(2026, 12, 6)),
        transactions: const [],
        now: today,
      );
      expect(result.remainingPiastres, 100000);
      expect(result.status, GoalStatus.overdue);
    });
  });
}
