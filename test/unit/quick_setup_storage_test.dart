import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/onboarding/presentation/providers/quick_setup_providers.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/budget_plan/domain/services/budget_plan_recalculator.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('fresh browser opens setup with no demo categories or transactions',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final state = await SharedPreferencesBudgetDataSource(prefs).loadState();

    expect(state.categories, isEmpty);
    expect(state.transactions, isEmpty);
    expect(state.settings['setupCompleted'], isFalse);
    expect(state.settings['setupStep'], 'welcome');
  });

  test('v2 migration auto-completes based on payload presence, not categories',
      () async {
    final raw = jsonEncode({
      'schemaVersion': 2,
      'categories': [],
      'transactions': [],
    });
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: raw,
    });
    final prefs = await SharedPreferences.getInstance();
    final state = await SharedPreferencesBudgetDataSource(prefs).loadState();

    expect(state.settings['setupCompleted'], isTrue);
    expect(
        prefs.getString(
          SharedPreferencesBudgetDataSource.preV3SnapshotKey,
        ),
        raw);
  });

  test('refresh after review draft resumes setup and never auto-completes',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final initial = await source.loadState();
    await source.saveState(initial.copyWith(settings: {
      ...initial.settings,
      'setupCompleted': false,
      'setupStep': 'review',
      'draft': {'step': 5, 'income': '20000'},
    }));

    final refreshed = await source.loadState();
    expect(refreshed.settings['setupCompleted'], isFalse);
    expect((refreshed.settings['draft'] as Map)['step'], 5);
    expect(refreshed.settings['setupStep'], 'review');
  });

  test('unknown setup step falls back to welcome', () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final state = await source.loadState();
    await source.saveState(state.copyWith(settings: {
      ...state.settings,
      'setupStep': 'future-step',
      'draft': {'step': 5, 'stepName': 'unknown'},
    }));

    final refreshed = await source.loadState();
    expect(refreshed.settings['setupStep'], 'welcome');
    expect((refreshed.settings['draft'] as Map)['step'], 0);
    expect(refreshed.settings['setupCompleted'], isFalse);
  });

  test('unknown future schema is refused without changing its payload',
      () async {
    const raw = '{"schemaVersion":99,"data":"future"}';
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: raw,
    });
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);

    await expectLater(source.loadState(), throwsA(isA<StorageFailure>()));
    await expectLater(
      source.saveState(const BudgetStoredState(
        categories: [],
        transactions: [],
      )),
      throwsA(isA<StorageFailure>()),
    );
    expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey), raw);
  });
  test('replace mode preserves transactions and referenced legacy categories',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final empty = await source.loadState();
    final food = const BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 50000,
    );
    final unused = const BudgetCategory.minorUnits(
      id: 'unused',
      name: 'Unused',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 25000,
    );
    final transaction = const MoneyTransaction.minorUnits(
      id: 'expense-1',
      title: 'Groceries',
      categoryId: 'food',
      amountMinorUnits: 1000,
      type: TxType.expense,
      date: DateTime(2026, 12, 1),
      note: '',
    );
    await source.saveState(empty.copyWith(
      categories: [food, unused],
      transactions: [transaction],
    ));

    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    await container.read(quickSetupControllerProvider).completeSetup(
      incomeMinor: 100000,
      planName: 'Custom',
      replaceExisting: true,
      buckets: [
        {
          'id': 'needs',
          'name': 'Needs',
          'percentage': 100,
          'type': 'spending',
          'categories': [
            {'name': 'Essentials', 'amountMinor': 100000}
          ],
        },
      ],
    );

    final updated = await source.loadState();
    expect(updated.transactions.single.id, 'expense-1');
    expect(updated.transactions.single.categoryId, 'food');
    expect(updated.categories.any((category) => category.id == 'food'), isTrue);
    expect(
        updated.categories.any((category) => category.id == 'unused'), isFalse);
    expect(
      updated.categories
          .where((category) => category.id == 'food')
          .single
          .monthlyLimitMinorUnits,
      0,
    );
  });

  test(
      'schema v3 with saved records and setupCompleted false still requires setup',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final initial = await source.loadState();
    final category = const BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 10000,
    );
    final transaction = MoneyTransaction.minorUnits(
      id: 'tx-existing',
      title: 'Lunch',
      categoryId: 'food',
      amountMinorUnits: 500,
      type: TxType.expense,
      date: DateTime(2026, 12, 1),
    );
    await source.saveState(initial.copyWith(
      categories: [category],
      transactions: [transaction],
      settings: {
        ...initial.settings,
        'setupCompleted': false,
      },
    ));

    final refreshed = await source.loadState();
    expect(refreshed.categories, hasLength(1));
    expect(refreshed.transactions, hasLength(1));
    expect(refreshed.settings['setupCompleted'], isFalse);
  });
  test('limit recalculation previews changes and applies only when requested',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final initial = await source.loadState();
    final food = BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 5000,
    );
    await source.saveState(initial.copyWith(
      categories: [food],
      settings: {
        ...initial.settings,
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 100000,
        'plan': {
          'name': 'Simple',
          'buckets': [
            {
              'id': 'needs',
              'name': 'Needs',
              'percentage': 100,
              'type': 'spending',
              'categoryIds': ['food'],
            },
          ],
        },
      },
    ));

    final service = BudgetPlanRecalculator(source);
    final preview = await service.preview();
    expect(preview.single.oldLimitMinor, 5000);
    expect(preview.single.newLimitMinor, 100000);
    expect((await source.loadState()).categories.single.monthlyLimitMinorUnits,
        5000);

    await service.apply();
    expect((await source.loadState()).categories.single.monthlyLimitMinorUnits,
        100000);
  });
  test(
      'editing a plan maps to existing category IDs instead of duplicating them',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);
    final initial = await source.loadState();
    final food = BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 5000,
    );
    await source.saveState(initial.copyWith(categories: [food]));

    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    await container.read(quickSetupControllerProvider).completeSetup(
      incomeMinor: 100000,
      planName: 'Mapped plan',
      buckets: [
        {
          'id': 'needs',
          'name': 'Needs',
          'percentage': 100,
          'type': 'spending',
          'categories': [
            {'id': 'food', 'name': 'Groceries', 'amountMinor': 100000},
          ],
        },
      ],
    );

    final updated = await source.loadState();
    expect(updated.categories, hasLength(1));
    expect(updated.categories.single.id, 'food');
    expect(updated.categories.single.name, 'Groceries');
    expect(updated.categories.single.monthlyLimitMinorUnits, 100000);
    expect(
      (updated.settings['plan'] as Map)['buckets'].single['categoryIds'],
      ['food'],
    );
  });
}
