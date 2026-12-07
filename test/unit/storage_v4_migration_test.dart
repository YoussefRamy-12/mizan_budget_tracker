import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('schema v3 migrates through v4 into schema v5 with exact backups',
      () async {
    final original = jsonEncode({
      'schemaVersion': 3,
      'categories': [
        {
          'id': 'food',
          'name': 'Food',
          'iconCode': 1,
          'colorValue': 1,
          'monthlyLimit': 25000,
        },
      ],
      'transactions': [
        {
          'id': 'old-expense',
          'title': 'Lunch',
          'categoryId': 'food',
          'amount': 1050,
          'type': 'expense',
          'date': '2026-11-30T00:00:00.000',
          'note': 'preserve me',
        },
      ],
      'settings': {
        'setupCompleted': false,
        'setupStep': 'income',
        'monthlyIncomeMinor': 125000,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
      },
    });
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: original,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);

    final state = await storage.loadState();
    expect(state.recurringRules, isEmpty);
    expect(state.settings['setupCompleted'], isFalse);
    expect(state.settings['setupStep'], 'income');
    expect(state.settings['monthlyIncomeMinor'], 125000);
    expect(state.categories.single.monthlyLimitMinorUnits, 25000);
    expect(state.transactions.single.id, 'old-expense');
    expect(state.transactions.single.amountMinorUnits, 1050);
    expect(state.transactions.single.note, 'preserve me');
    expect(
      prefs.getString(SharedPreferencesBudgetDataSource.preV4SnapshotKey),
      original,
    );
    final upgraded = jsonDecode(
      prefs.getString(SharedPreferencesBudgetDataSource.storageKey)!,
    ) as Map<String, dynamic>;
    expect(upgraded['schemaVersion'], 5);
    expect(upgraded['recurringRules'], isEmpty);
    expect(upgraded['goals'], isEmpty);
    expect((upgraded['transactions'] as List).single['goalId'], isNull);
    final v4Snapshot = jsonDecode(
      prefs.getString(SharedPreferencesBudgetDataSource.preV5SnapshotKey)!,
    ) as Map<String, dynamic>;
    expect(v4Snapshot['schemaVersion'], 4);
    expect(upgraded['categories'], isNotEmpty);
    expect(upgraded['transactions'], hasLength(1));

    await storage.loadState();
    expect(
      prefs.getString(SharedPreferencesBudgetDataSource.preV4SnapshotKey),
      original,
    );
  });
}
