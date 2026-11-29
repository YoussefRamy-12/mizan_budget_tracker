import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/formatting/currency_formatters.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Domain Entities & Formatters', () {
    test('CurrencyFormatters.formatEgp formats numbers accurately', () {
      expect(CurrencyFormatters.formatEgp(1250.5), 'EGP 1,250.5');
      expect(CurrencyFormatters.formatEgp(0), 'EGP 0');
      expect(CurrencyFormatters.formatEgp(1000000), 'EGP 1,000,000');
    });

    test('BudgetCategory serializes and deserializes correctly', () {
      final category = BudgetCategory(
        id: 'food',
        name: 'Food & Drinks',
        iconCode: 58742,
        colorValue: 4294942568,
        monthlyLimit: 3500.0,
      );

      final json = category.toJson();
      final fromJson = BudgetCategory.fromJson(json);

      expect(fromJson, equals(category));
      expect(fromJson.name, 'Food & Drinks');
      expect(fromJson.monthlyLimit, 3500.0);
    });

    test('MoneyTransaction serializes and deserializes correctly', () {
      final now = DateTime(2026, 10, 20, 14, 30);
      final tx = MoneyTransaction(
        id: 'tx_123',
        title: 'Lunch with team',
        categoryId: 'food',
        amount: 250.75,
        type: TxType.expense,
        date: now,
        note: 'Special treat',
      );

      final json = tx.toJson();
      final fromJson = MoneyTransaction.fromJson(json);

      expect(fromJson, equals(tx));
      expect(fromJson.type, TxType.expense);
      expect(fromJson.amount, 250.75);
    });
  });

  group('SharedPreferencesBudgetDataSource', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
        'seeds initial default categories and demo transactions on first launch',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final dataSource = SharedPreferencesBudgetDataSource(prefs);

      final state = await dataSource.loadState();

      expect(state.categories.length, 7);
      expect(state.categories.first.id, 'food');
      expect(state.transactions.length, 4);

      // Verify it was written to storage with the expected key
      final storedRaw = prefs.getString('mizan_budget_state_v1');
      expect(storedRaw, isNotNull);
      final decoded = jsonDecode(storedRaw!) as Map<String, dynamic>;
      expect(decoded['schemaVersion'], 2);
      expect(decoded.containsKey('categories'), isTrue);
      expect(decoded.containsKey('transactions'), isTrue);
    });

    test('preserves existing saved data without overwriting with defaults',
        () async {
      final existingState = {
        'categories': [
          {
            'id': 'custom_cat',
            'name': 'Hobbies',
            'iconCode': 100,
            'colorValue': 4280000000,
            'monthlyLimit': 1200.0,
          }
        ],
        'transactions': [
          {
            'id': 'tx_99',
            'title': 'Paint kit',
            'categoryId': 'custom_cat',
            'amount': 300.0,
            'type': 'expense',
            'date': '2026-10-15T12:00:00.000',
            'note': 'Acrylics',
          }
        ]
      };

      SharedPreferences.setMockInitialValues({
        'mizan_budget_state_v1': jsonEncode(existingState),
      });

      final prefs = await SharedPreferences.getInstance();
      final dataSource = SharedPreferencesBudgetDataSource(prefs);

      final state = await dataSource.loadState();

      expect(state.categories.length, 1);
      expect(state.categories.first.name, 'Hobbies');
      expect(state.transactions.length, 1);
      expect(state.transactions.first.title, 'Paint kit');
    });

    test('saves updated state and retains exact JSON structure', () async {
      final prefs = await SharedPreferences.getInstance();
      final dataSource = SharedPreferencesBudgetDataSource(prefs);

      final newCat = BudgetCategory(
        id: 'investments',
        name: 'Investments',
        iconCode: 200,
        colorValue: 4290000000,
        monthlyLimit: 5000,
      );

      final updatedState = BudgetStoredState(
        categories: [newCat],
        transactions: const [],
      );

      await dataSource.saveState(updatedState);

      final loadedState = await dataSource.loadState();
      expect(loadedState.categories.length, 1);
      expect(loadedState.categories.first.id, 'investments');
      expect(loadedState.transactions, isEmpty);
    });
  });
}
