import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../defaults/default_seed_data.dart';

@immutable
class BudgetStoredState {
  const BudgetStoredState({
    required this.categories,
    required this.transactions,
  });

  final List<BudgetCategory> categories;
  final List<MoneyTransaction> transactions;

  BudgetStoredState copyWith({
    List<BudgetCategory>? categories,
    List<MoneyTransaction>? transactions,
  }) {
    return BudgetStoredState(
      categories: categories ?? this.categories,
      transactions: transactions ?? this.transactions,
    );
  }
}

abstract class BudgetStorageDataSource {
  Future<BudgetStoredState> loadState();
  Future<void> saveState(BudgetStoredState state);
}

class SharedPreferencesBudgetDataSource implements BudgetStorageDataSource {
  SharedPreferencesBudgetDataSource(this._prefs);

  final SharedPreferences _prefs;
  static const String storageKey = 'mizan_budget_state_v1';

  @override
  Future<BudgetStoredState> loadState() async {
    final raw = _prefs.getString(storageKey);
    if (raw == null) {
      final initialCategories = DefaultSeedData.createDefaultCategories();
      final initialTransactions = DefaultSeedData.createDefaultTransactions();
      final initialState = BudgetStoredState(
        categories: initialCategories,
        transactions: initialTransactions,
      );
      await saveState(initialState);
      return initialState;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      final rawCategories = decoded['categories'] as List? ?? [];
      final categories = <BudgetCategory>[];
      for (final item in rawCategories) {
        if (item is Map) {
          try {
            categories
                .add(BudgetCategory.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {
            // Ignore single corrupted category entry without crashing entire dataset
          }
        }
      }

      final rawTransactions = decoded['transactions'] as List? ?? [];
      final transactions = <MoneyTransaction>[];
      for (final item in rawTransactions) {
        if (item is Map) {
          try {
            transactions.add(
                MoneyTransaction.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {
            // Ignore single corrupted transaction entry
          }
        }
      }

      return BudgetStoredState(
        categories: categories.isEmpty
            ? DefaultSeedData.createDefaultCategories()
            : categories,
        transactions: transactions,
      );
    } catch (e) {
      debugPrint('Error reading stored budget state: $e');
      throw const StorageFailure('Failed to decode stored budget data');
    }
  }

  @override
  Future<void> saveState(BudgetStoredState state) async {
    try {
      final payload = jsonEncode({
        'categories': state.categories.map((e) => e.toJson()).toList(),
        'transactions': state.transactions.map((e) => e.toJson()).toList(),
      });
      final success = await _prefs.setString(storageKey, payload);
      if (!success) {
        throw const StorageFailure(
            'Failed to persist budget state to SharedPreferences');
      }
    } catch (e) {
      if (e is StorageFailure) rethrow;
      throw StorageFailure(e.toString());
    }
  }
}
