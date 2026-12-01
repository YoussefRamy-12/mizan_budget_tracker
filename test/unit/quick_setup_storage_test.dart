import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('fresh browser opens setup with no demo categories or transactions', () async {
    final prefs = await SharedPreferences.getInstance();
    final state = await SharedPreferencesBudgetDataSource(prefs).loadState();

    expect(state.categories, isEmpty);
    expect(state.transactions, isEmpty);
    expect(state.settings['setupCompleted'], isFalse);
    expect(state.settings['setupStep'], 'welcome');
  });

  test('v2 migration auto-completes based on payload presence, not categories', () async {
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
    expect(prefs.getString(
      SharedPreferencesBudgetDataSource.preV3SnapshotKey,
    ), raw);
  });

  test('refresh after review draft resumes setup and never auto-completes', () async {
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
    }));

    final refreshed = await source.loadState();
    expect(refreshed.settings['setupStep'], 'welcome');
    expect(refreshed.settings['setupCompleted'], isFalse);
  });

  test('unknown future schema is refused without changing its payload', () async {
    const raw = '{"schemaVersion":99,"data":"future"}';
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: raw,
    });
    final prefs = await SharedPreferences.getInstance();
    final source = SharedPreferencesBudgetDataSource(prefs);

    await expectLater(source.loadState(), throwsA(isA<StorageFailure>()));
    expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey), raw);
  });
}
