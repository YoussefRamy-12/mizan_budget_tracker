import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/core/money/money_units.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('MoneyUnits', () {
    test('converts decimal and scientific notation with half-away rounding',
        () {
      expect(MoneyUnits.fromDecimalString('0.1'), 10);
      expect(MoneyUnits.fromDecimalString('0.2'), 20);
      expect(MoneyUnits.fromDecimalString('0.3'), 30);
      expect(MoneyUnits.fromDecimalString('19.99'), 1999);
      expect(MoneyUnits.fromDecimalString('1e8'), 10000000000);
      expect(MoneyUnits.fromDecimalString('1.005'), 101);
      expect(MoneyUnits.fromDecimalString('-1.005'), -101);
      expect(MoneyUnits.fromDecimalString('0.0049'), 0);
      expect(MoneyUnits.fromDecimalString('-0.0049'), 0);
    });
  });
  group('Schema v1 to v5 migration', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test(
        'migrates tricky legacy values, sums small amounts, and snapshots raw v1',
        () async {
      final small = List.generate(
          1000,
          (i) => {
                'id': 'small_$i',
                'title': 'Small',
                'categoryId': 'food',
                'amount': 0.01,
                'type': 'expense',
                'date': '2026-10-20T10:00:00.000',
              });
      final transactions = [
        {
          'id': 't01',
          'title': 'a',
          'categoryId': 'food',
          'amount': 0.1,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        },
        {
          'id': 't02',
          'title': 'b',
          'categoryId': 'food',
          'amount': 0.2,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        },
        {
          'id': 't03',
          'title': 'c',
          'categoryId': 'food',
          'amount': 0.3,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        },
        {
          'id': 't04',
          'title': 'd',
          'categoryId': 'food',
          'amount': 19.99,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        },
        {
          'id': 't05',
          'title': 'large',
          'categoryId': 'food',
          'amount': 1e8,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        },
        ...small,
      ];
      final v1 = jsonEncode({
        'categories': [
          {
            'id': 'food',
            'name': 'Food',
            'iconCode': 1,
            'colorValue': 1,
            'monthlyLimit': 0.3
          }
        ],
        'transactions': transactions,
      });
      SharedPreferences.setMockInitialValues(
          {SharedPreferencesBudgetDataSource.storageKey: v1});
      final prefs = await SharedPreferences.getInstance();
      final source = SharedPreferencesBudgetDataSource(prefs);
      final state = await source.loadState();
      expect(state.categories.single.monthlyLimitMinorUnits, 30);
      expect(
          state.transactions.firstWhere((t) => t.id == 't01').amountMinorUnits,
          10);
      expect(
          state.transactions.firstWhere((t) => t.id == 't02').amountMinorUnits,
          20);
      expect(
          state.transactions.firstWhere((t) => t.id == 't03').amountMinorUnits,
          30);
      expect(
          state.transactions.firstWhere((t) => t.id == 't04').amountMinorUnits,
          1999);
      expect(
          state.transactions.firstWhere((t) => t.id == 't05').amountMinorUnits,
          10000000000);
      final smallTotal = state.transactions
          .where((t) => t.id.startsWith('small_'))
          .fold<int>(0, (sum, t) => sum + t.amountMinorUnits);
      expect(smallTotal, 1000);
      final migratedRaw =
          prefs.getString(SharedPreferencesBudgetDataSource.storageKey)!;
      final migrated = jsonDecode(migratedRaw) as Map<String, dynamic>;
      expect(migrated['schemaVersion'], 5);
      expect(migrated['goals'], isEmpty);
      expect((migrated['transactions'] as List).first['goalId'], isNull);
      expect(migrated['recurringRules'], isEmpty);
      expect(
          (migrated['transactions'] as List)
              .firstWhere((t) => t['id'] == 't04')['amount'],
          1999);
      expect(
          prefs
              .getString(SharedPreferencesBudgetDataSource.recoverySnapshotKey),
          v1);
    });
    test('is idempotent on subsequent loads', () async {
      final v1 = jsonEncode({
        'categories': [
          {
            'id': 'food',
            'name': 'Food',
            'iconCode': 1,
            'colorValue': 1,
            'monthlyLimit': 12.34
          }
        ],
        'transactions': [
          {
            'id': 't1',
            'title': 'Lunch',
            'categoryId': 'food',
            'amount': 0.3,
            'type': 'expense',
            'date': '2026-10-20T10:00:00.000'
          }
        ],
      });
      SharedPreferences.setMockInitialValues(
          {SharedPreferencesBudgetDataSource.storageKey: v1});
      final prefs = await SharedPreferences.getInstance();
      final source = SharedPreferencesBudgetDataSource(prefs);
      await source.loadState();
      final firstRaw =
          prefs.getString(SharedPreferencesBudgetDataSource.storageKey);
      await source.loadState();
      expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey),
          firstRaw);
      expect(jsonDecode(firstRaw!)['transactions'][0]['amount'], 30);
    });
    test(
        'does not overwrite corrupt v1 payload or create a misleading snapshot',
        () async {
      final corrupt = jsonEncode({
        'categories': [
          {'id': 'food', 'name': 'Food', 'monthlyLimit': 0.3}
        ],
        'transactions': [
          {'id': 'broken', 'amount': 'not-money'}
        ],
      });
      SharedPreferences.setMockInitialValues(
          {SharedPreferencesBudgetDataSource.storageKey: corrupt});
      final prefs = await SharedPreferences.getInstance();
      final source = SharedPreferencesBudgetDataSource(prefs);
      await expectLater(source.loadState(), throwsA(isA<StorageFailure>()));
      expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey),
          corrupt);
      expect(
          prefs
              .getString(SharedPreferencesBudgetDataSource.recoverySnapshotKey),
          isNull);
    });
    test('rejects corrupted schema v2 payload without overwriting it',
        () async {
      final corrupt = jsonEncode({
        'schemaVersion': 2,
        'categories': [
          {
            'id': 'food',
            'name': 'Food',
            'iconCode': 1,
            'colorValue': 1,
            'monthlyLimit': 1.5
          }
        ],
        'transactions': [],
      });
      SharedPreferences.setMockInitialValues(
          {SharedPreferencesBudgetDataSource.storageKey: corrupt});
      final prefs = await SharedPreferences.getInstance();
      final source = SharedPreferencesBudgetDataSource(prefs);
      await expectLater(source.loadState(), throwsA(isA<StorageFailure>()));
      expect(prefs.getString(SharedPreferencesBudgetDataSource.storageKey),
          corrupt);
    });
  });
}
