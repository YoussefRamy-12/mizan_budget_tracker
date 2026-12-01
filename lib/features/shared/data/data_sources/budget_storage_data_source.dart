import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/money/money_units.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../defaults/default_seed_data.dart';

@immutable
class BudgetStoredState {
  const BudgetStoredState(
      {required this.categories, required this.transactions});
  final List<BudgetCategory> categories;
  final List<MoneyTransaction> transactions;
  BudgetStoredState copyWith(
          {List<BudgetCategory>? categories,
          List<MoneyTransaction>? transactions}) =>
      BudgetStoredState(
          categories: categories ?? this.categories,
          transactions: transactions ?? this.transactions);
}

abstract class BudgetStorageDataSource {
  Future<BudgetStoredState> loadState();
  Future<void> saveState(BudgetStoredState state);
}

class SharedPreferencesBudgetDataSource implements BudgetStorageDataSource {
  SharedPreferencesBudgetDataSource(this._prefs);
  final SharedPreferences _prefs;
  static const String storageKey = 'mizan_budget_state_v1';
  // SharedPreferences web prefixes keys in localStorage with "flutter.".
  static const String browserStorageKey = 'flutter.mizan_budget_state_v1';
  static const int currentSchemaVersion = 2;
  static const String recoverySnapshotKey =
      'mizan_budget_state_v1_pre_v2_snapshot';

  @override
  Future<BudgetStoredState> loadState() async {
    // SharedPreferences' legacy API caches values in memory. reload() refreshes
    // its cache from localStorage before each repository read-modify-write.
    await _prefs.reload();
    final raw = _prefs.getString(storageKey);
    if (raw == null) {
      final initial = BudgetStoredState(
          categories: DefaultSeedData.createDefaultCategories(),
          transactions: DefaultSeedData.createDefaultTransactions());
      await saveState(initial);
      return initial;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Stored payload must be an object');
      }
      final map = Map<String, dynamic>.from(decoded);
      final version = map['schemaVersion'] ?? 1;
      if (version is! int) {
        throw const FormatException('Invalid schemaVersion');
      }
      if (version == 1) {
        final migrated = _migrateV1(map);
        _validateV2(migrated);
        if (_prefs.getString(recoverySnapshotKey) == null) {
          try {
            final saved = await _prefs.setString(recoverySnapshotKey, raw);
            if (!saved) {
              throw const StorageFailure(
                  'Could not preserve the pre-migration recovery snapshot. Migration was not applied.');
            }
          } catch (error) {
            if (error is StorageFailure) rethrow;
            if (_isQuotaExceeded(error)) {
              throw const StorageFailure(
                  'Your browser storage is full. Export a backup and free up storage before migrating your budget.');
            }
            rethrow;
          }
        }
        final state = _stateFromV2(migrated);
        await _writePayload(migrated);
        return state;
      }
      if (version != currentSchemaVersion) {
        throw FormatException('Unsupported storage schema version: $version');
      }
      _validateV2(map);
      return _stateFromV2(map);
    } on StorageFailure {
      rethrow;
    } catch (error) {
      debugPrint('Error reading stored budget state: $error');
      throw StorageFailure(
          'Stored budget data is invalid. Your original data was preserved. Details: $error');
    }
  }

  Map<String, dynamic> _migrateV1(Map<String, dynamic> v1) {
    final categories = v1['categories'];
    final transactions = v1['transactions'];
    if (categories is! List || transactions is! List) {
      throw const FormatException(
          'Legacy payload must contain categories and transactions lists');
    }
    final migratedCategories = <Map<String, dynamic>>[];
    for (final item in categories) {
      if (item is! Map) {
        throw const FormatException('Corrupted category entry');
      }
      final row = Map<String, dynamic>.from(item);
      final limit = row['monthlyLimit'] ?? 0;
      if (limit is! num) {
        throw const FormatException(
            'Category monthlyLimit must be numeric in schema v1');
      }
      row['monthlyLimit'] = MoneyUnits.fromLegacyJsonNumber(limit);
      migratedCategories.add(row);
    }
    final migratedTransactions = <Map<String, dynamic>>[];
    for (final item in transactions) {
      if (item is! Map) {
        throw const FormatException('Corrupted transaction entry');
      }
      final row = Map<String, dynamic>.from(item);
      final amount = row['amount'];
      if (amount is! num) {
        throw const FormatException(
            'Transaction amount must be numeric in schema v1');
      }
      row['amount'] = MoneyUnits.fromLegacyJsonNumber(amount);
      migratedTransactions.add(row);
    }
    return {
      ...v1,
      'schemaVersion': currentSchemaVersion,
      'categories': migratedCategories,
      'transactions': migratedTransactions
    };
  }

  void _validateV2(Map<String, dynamic> map) {
    final categories = map['categories'];
    final transactions = map['transactions'];
    if (categories is! List || transactions is! List) {
      throw const FormatException(
          'Schema v2 payload must contain categories and transactions lists');
    }
    final categoryIds = <String>{};
    for (final item in categories) {
      if (item is! Map) {
        throw const FormatException('Corrupted category entry');
      }
      final row = Map<String, dynamic>.from(item);
      if (row['id'] is! String ||
          (row['id'] as String).trim().isEmpty ||
          row['name'] is! String ||
          (row['name'] as String).trim().isEmpty ||
          row['monthlyLimit'] is! int ||
          (row['monthlyLimit'] as int) < 0 ||
          (row['iconCode'] != null && row['iconCode'] is! num) ||
          (row['colorValue'] != null && row['colorValue'] is! num)) {
        throw const FormatException('Invalid category data in schema v2');
      }
      if (!categoryIds.add(row['id'] as String)) {
        throw const FormatException('Duplicate category ID');
      }
    }
    final transactionIds = <String>{};
    for (final item in transactions) {
      if (item is! Map) {
        throw const FormatException('Corrupted transaction entry');
      }
      final row = Map<String, dynamic>.from(item);
      if (row['id'] is! String ||
          (row['id'] as String).trim().isEmpty ||
          row['amount'] is! int ||
          (row['amount'] as int) <= 0 ||
          (row['type'] != 'income' && row['type'] != 'expense') ||
          row['date'] is! String ||
          DateTime.tryParse(row['date'] as String) == null ||
          row['categoryId'] is! String ||
          (row['categoryId'] as String).trim().isEmpty ||
          (row['title'] != null && row['title'] is! String) ||
          (row['note'] != null && row['note'] is! String)) {
        throw const FormatException('Invalid transaction data in schema v2');
      }
      if (!transactionIds.add(row['id'] as String)) {
        throw const FormatException('Duplicate transaction ID');
      }
      if (row['type'] == 'expense' &&
          !categoryIds.contains(row['categoryId'])) {
        throw const FormatException('Expense references an unknown category');
      }
      if (row['type'] == 'income' && row['categoryId'] != 'income') {
        throw const FormatException(
            'Income must use the reserved income category');
      }
    }
  }

  BudgetStoredState _stateFromV2(Map<String, dynamic> map) => BudgetStoredState(
      categories: (map['categories'] as List)
          .map((item) =>
              BudgetCategory.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      transactions: (map['transactions'] as List)
          .map((item) =>
              MoneyTransaction.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList());

  Future<void> _writePayload(Map<String, dynamic> payload) async {
    try {
      final ok = await _prefs.setString(storageKey, jsonEncode(payload));
      if (!ok) throw const StorageFailure('Failed to persist budget state');
    } catch (error) {
      if (error is StorageFailure) rethrow;
      if (_isQuotaExceeded(error)) {
        throw const StorageFailure(
            'Your browser storage is full. Export a budget backup, then free up browser storage before saving again.');
      }
      throw StorageFailure('Failed to persist budget state: $error');
    }
  }

  bool _isQuotaExceeded(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('quotaexceedederror') ||
        text.contains('quota exceeded') ||
        text.contains('storage quota') ||
        text.contains('storage is full');
  }

  @override
  Future<void> saveState(BudgetStoredState state) async {
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'categories': state.categories.map((e) => e.toJson()).toList(),
      'transactions': state.transactions.map((e) => e.toJson()).toList()
    };
    _validateV2(payload);
    await _writePayload(payload);
  }
}
