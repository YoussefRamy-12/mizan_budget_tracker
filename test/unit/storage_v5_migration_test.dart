import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';

Map<String, dynamic> v4Payload() => {
      'schemaVersion': 4,
      'categories': [
        {
          'id': 'savings',
          'name': 'Savings',
          'iconCode': 1,
          'colorValue': 1,
          'monthlyLimit': 0,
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
          'note': 'keep exactly',
        },
      ],
      'recurringRules': [
        {
          'id': 'rule-1',
          'type': 'expense',
          'amount': 10000,
          'categoryId': 'savings',
          'title': 'Monthly saving',
          'note': '',
          'frequency': 'monthly',
          'interval': 1,
          'startDate': '2026-01-01',
          'endDate': null,
          'isPaused': false,
          'lastPostedDate': '2026-11-01',
        },
      ],
      'settings': {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 150000,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
        'lastBackupExportedAt': '2026-12-01T10:00:00.000',
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('v4 to v5 preserves data and snapshots exact v4 payload', () async {
    final original = jsonEncode(v4Payload());
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: original,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);

    final state = await storage.loadState();
    expect(prefs.getString(SharedPreferencesBudgetDataSource.preV5SnapshotKey),
        original);
    expect(state.transactions.single.id, 'tx-1');
    expect(state.transactions.single.goalId, isNull);
    expect(state.recurringRules.single.id, 'rule-1');
    expect(state.settings['monthlyIncomeMinor'], 150000);
    expect(state.settings['lastBackupExportedAt'], '2026-12-01T10:00:00.000');
    expect(state.goals, isEmpty);

    final upgraded = jsonDecode(
      prefs.getString(SharedPreferencesBudgetDataSource.storageKey)!,
    ) as Map<String, dynamic>;
    expect(upgraded['schemaVersion'], 5);
    expect(upgraded['goals'], isEmpty);
    expect((upgraded['transactions'] as List).single['goalId'], isNull);
    expect(upgraded['recurringRules'], hasLength(1));
    expect(upgraded['settings'], v4Payload()['settings']);
  });

  test('v4 to v5 migration is idempotent and keeps original snapshot',
      () async {
    final original = jsonEncode(v4Payload());
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: original,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);

    await storage.loadState();
    final snapshot = prefs.getString(
      SharedPreferencesBudgetDataSource.preV5SnapshotKey,
    );
    final upgraded = prefs.getString(
      SharedPreferencesBudgetDataSource.storageKey,
    );
    await storage.loadState();

    expect(prefs.getString(SharedPreferencesBudgetDataSource.preV5SnapshotKey),
        snapshot);
    expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey),
        upgraded);
  });

  test('unknown future schema is refused without touching its payload',
      () async {
    final future = jsonEncode({
      'schemaVersion': 6,
      'categories': [],
      'transactions': [],
      'recurringRules': [],
      'goals': [],
      'settings': {},
      'futureField': 'keep',
    });
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: future,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);

    await expectLater(storage.loadState(), throwsA(isA<StorageFailure>()));
    expect(
        prefs.getString(SharedPreferencesBudgetDataSource.storageKey), future);
    expect(
      prefs.getString(SharedPreferencesBudgetDataSource.preV5SnapshotKey),
      isNull,
    );
  });

  test('corrupt payload is not overwritten and no migration backup is forged',
      () async {
    const corrupt = '{"schemaVersion":4,"transactions":[';
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: corrupt,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);

    await expectLater(storage.loadState(), throwsA(isA<StorageFailure>()));
    expect(
        prefs.getString(SharedPreferencesBudgetDataSource.storageKey), corrupt);
    expect(
      prefs.getString(SharedPreferencesBudgetDataSource.preV5SnapshotKey),
      isNull,
    );
  });
}
