import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/money/money_units.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';
import '../../../goals/domain/entities/goal.dart';

@immutable
class BudgetStoredState {
  const BudgetStoredState({
    required this.categories,
    required this.transactions,
    this.recurringRules = const [],
    this.goals = const [],
    this.settings = const {
      'setupCompleted': false,
      'setupStep': 'welcome',
      'monthlyIncomeMinor': 0,
      'currency': 'EGP',
      'plan': null,
      'draft': null,
      'lastBackupExportedAt': null,
    },
  });
  final List<BudgetCategory> categories;
  final List<MoneyTransaction> transactions;
  final List<RecurringRule> recurringRules;
  final List<Goal> goals;
  final Map<String, dynamic> settings;

  BudgetStoredState copyWith({
    List<BudgetCategory>? categories,
    List<MoneyTransaction>? transactions,
    List<RecurringRule>? recurringRules,
    List<Goal>? goals,
    Map<String, dynamic>? settings,
  }) =>
      BudgetStoredState(
        categories: categories ?? this.categories,
        transactions: transactions ?? this.transactions,
        recurringRules: recurringRules ?? this.recurringRules,
        goals: goals ?? this.goals,
        settings: settings ?? this.settings,
      );
}

abstract class BudgetStorageDataSource {
  Future<BudgetStoredState> loadState();
  Future<void> saveState(BudgetStoredState state);
}

/// Minimal string-storage seam. SharedPreferences remains the production
/// default; tests can inject a deterministic backend for failure scenarios.
abstract interface class BudgetStorageBackend {
  Future<void> reload();
  String? getString(String key);
  Future<bool> setString(String key, String value);
  Future<bool> remove(String key);
}

class SharedPreferencesBudgetStorageBackend implements BudgetStorageBackend {
  SharedPreferencesBudgetStorageBackend(this._preferences);

  final SharedPreferences _preferences;

  @override
  Future<void> reload() => _preferences.reload();

  @override
  String? getString(String key) => _preferences.getString(key);

  @override
  Future<bool> setString(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<bool> remove(String key) => _preferences.remove(key);
}

class SharedPreferencesBudgetDataSource implements BudgetStorageDataSource {
  SharedPreferencesBudgetDataSource(
    SharedPreferences preferences, {
    BudgetStorageBackend? backend,
  }) : _storage = backend ?? SharedPreferencesBudgetStorageBackend(preferences);

  /// Creates a data source with an injected backend, primarily for tests.
  SharedPreferencesBudgetDataSource.withBackend(this._storage);

  final BudgetStorageBackend _storage;
  static const String storageKey = 'mizan_budget_state_v1';
  // SharedPreferences web prefixes keys in localStorage with "flutter.".
  static const String browserStorageKey = 'flutter.mizan_budget_state_v1';
  static const int currentSchemaVersion = 5;
  static const String recoverySnapshotKey =
      'mizan_budget_state_v1_pre_v2_snapshot';
  static const String preV3SnapshotKey =
      'mizan_budget_state_v1_pre_v3_snapshot';
  static const String preV4SnapshotKey =
      'mizan_budget_state_v1_pre_v4_snapshot';
  static const String preV5SnapshotKey =
      'mizan_budget_state_v1_pre_v5_snapshot';

  @override
  Future<BudgetStoredState> loadState() async {
    await _storage.reload();
    final raw = _storage.getString(storageKey);
    if (raw == null) {
      const fresh = BudgetStoredState(
        categories: [],
        transactions: [],
        settings: {
          'setupCompleted': false,
          'setupStep': 'welcome',
          'monthlyIncomeMinor': 0,
          'currency': 'EGP',
          'plan': null,
          'draft': null,
          'lastBackupExportedAt': null,
        },
      );
      // Keep an empty browser genuinely uninitialized until the user saves a
      // wizard step. This lets the wizard render even when initial storage is
      // unavailable; the attempted step save can then show an inline error.
      return fresh;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Stored payload must be an object');
      }
      var map = Map<String, dynamic>.from(decoded);
      final originalRaw = raw;
      var migrationRaw = raw;
      var version = map['schemaVersion'] ?? 1;
      if (version is! int || version < 1) {
        throw const FormatException('Invalid schemaVersion');
      }
      // Never downgrade or rewrite a payload produced by a newer application.
      if (version > currentSchemaVersion) {
        throw FormatException(
          'Stored schema $version is newer than supported schema $currentSchemaVersion. This app will not write to it.',
        );
      }

      if (version == 1) {
        final migratedV2 = _migrateV1(map);
        _validateV2(migratedV2);
        if (_storage.getString(recoverySnapshotKey) == null) {
          await _saveSnapshot(recoverySnapshotKey, raw);
        }
        map = migratedV2;
        version = 2;
        migrationRaw = jsonEncode(migratedV2);
      }

      if (version == 2) {
        _validateV2(map);
        if (_storage.getString(preV3SnapshotKey) == null) {
          // The exact source payload is retained before the v2 -> v3 write.
          await _saveSnapshot(preV3SnapshotKey, migrationRaw);
        }
        // A payload existed before v3 migration, so this is an existing
        // installation regardless of whether its category list is empty.
        final upgraded = <String, dynamic>{
          ...map,
          'schemaVersion': 3,
          'settings': _defaultSettings(setupCompleted: true),
        };
        _validateV3(upgraded);
        map = upgraded;
        version = 3;
        migrationRaw = jsonEncode(upgraded);
      }

      if (version == 3) {
        _validateV3(map);
        if (_storage.getString(preV4SnapshotKey) == null) {
          // Preserve the exact pre-upgrade payload before the schema v4 write.
          await _saveSnapshot(preV4SnapshotKey, originalRaw);
        }
        final upgraded = <String, dynamic>{
          ...map,
          'schemaVersion': 4,
          'recurringRules': <Map<String, dynamic>>[],
        };
        _validateV4(upgraded);
        await _writePayload(upgraded);
        map = upgraded;
        version = 4;
        migrationRaw = jsonEncode(upgraded);
      }

      if (version == 4) {
        _validateV4(map);
        if (_storage.getString(preV5SnapshotKey) == null) {
          // Preserve the exact v4 payload before adding goal metadata.
          await _saveSnapshot(preV5SnapshotKey, migrationRaw);
        }
        final upgradedTransactions = (map['transactions'] as List).map((item) {
          final row = Map<String, dynamic>.from(item as Map);
          row.putIfAbsent('goalId', () => null);
          return row;
        }).toList();
        final upgraded = <String, dynamic>{
          ...map,
          'schemaVersion': 5,
          'transactions': upgradedTransactions,
          'goals': <Map<String, dynamic>>[],
        };
        _validateV5(upgraded);
        await _writePayload(upgraded);
        return _stateFromV5(upgraded);
      }

      if (version != currentSchemaVersion) {
        throw FormatException('Unsupported storage schema version: $version');
      }
      _validateV5(map);
      final settings = _normalizedSettings(map['settings']);
      if (!mapEquals(settings, map['settings'])) {
        map = {...map, 'settings': settings};
      }
      return _stateFromV5(map);
    } on StorageFailure {
      rethrow;
    } catch (error) {
      debugPrint('Error reading stored budget state: $error');
      throw StorageFailure(
        'Stored budget data is invalid. Your original data was preserved. Details: $error',
      );
    }
  }

  Map<String, dynamic> _defaultSettings({required bool setupCompleted}) => {
        'setupCompleted': setupCompleted,
        'setupStep': 'welcome',
        'monthlyIncomeMinor': 0,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
        'lastBackupExportedAt': null,
      };

  Map<String, dynamic> _normalizedSettings(dynamic value) {
    final settings = Map<String, dynamic>.from(value as Map);
    settings.putIfAbsent('lastBackupExportedAt', () => null);
    const steps = {
      'welcome',
      'currency',
      'income',
      'choosePlan',
      'customize',
      'review',
      'finish',
    };
    if (!steps.contains(settings['setupStep'])) {
      settings['setupStep'] = 'welcome';
      if (settings['draft'] is Map) {
        settings['draft'] = {
          ...Map<String, dynamic>.from(settings['draft'] as Map),
          'step': 0,
          'stepName': 'welcome',
        };
      }
    }
    return settings;
  }

  Future<void> _saveSnapshot(String key, String raw) async {
    try {
      final saved = await _storage.setString(key, raw);
      if (!saved) {
        throw const StorageFailure(
          'Could not preserve the pre-migration recovery snapshot. Migration was not applied.',
        );
      }
    } catch (error) {
      if (error is StorageFailure) rethrow;
      if (_isQuotaExceeded(error)) {
        throw const StorageFailure(
          'Your browser storage is full. Nothing was changed. Export a backup and free up storage before retrying the migration.',
        );
      }
      throw StorageFailure(
          'Could not save migration snapshot. Migration was not applied and the original data was not changed: $error');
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
      'schemaVersion': 2,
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
          (row['monthlyLimit'] as int) > MoneyUnits.maximumSafeMinorUnits ||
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
          (row['amount'] as int) > MoneyUnits.maximumSafeMinorUnits ||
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

  void _validateV3(Map<String, dynamic> map) {
    _validateV2(map);
    final settings = map['settings'];
    if (settings is! Map) {
      throw const FormatException('Schema v3 payload must contain settings.');
    }
    final value = Map<String, dynamic>.from(settings);
    if (value['setupCompleted'] is! bool ||
        value['setupStep'] is! String ||
        value['monthlyIncomeMinor'] is! int ||
        (value['monthlyIncomeMinor'] as int) < 0 ||
        (value['monthlyIncomeMinor'] as int) >
            MoneyUnits.maximumSafeMinorUnits ||
        value['currency'] != 'EGP' ||
        (value['lastBackupExportedAt'] != null &&
            (value['lastBackupExportedAt'] is! String ||
                DateTime.tryParse(
                      value['lastBackupExportedAt'] as String,
                    ) ==
                    null)) ||
        (value['plan'] != null && value['plan'] is! Map) ||
        (value['draft'] != null && value['draft'] is! Map)) {
      throw const FormatException('Invalid settings in schema v3.');
    }

    final plan = value['plan'];
    if (plan is Map) {
      final buckets = plan['buckets'];
      if (plan['name'] is! String ||
          (plan['name'] as String).trim().isEmpty ||
          (plan['name'] as String).length > 40 ||
          buckets is! List ||
          buckets.isEmpty ||
          buckets.length > 12) {
        throw const FormatException('Invalid budget plan in schema v3.');
      }
      final categoryIds = (map['categories'] as List)
          .map((item) => (item as Map)['id'] as String)
          .toSet();
      final referencedIds = <String>{};
      var percentageTotal = 0;
      var categoryCount = 0;
      for (final item in buckets) {
        if (item is! Map) {
          throw const FormatException('Invalid budget plan bucket.');
        }
        final bucket = Map<String, dynamic>.from(item);
        final ids = bucket['categoryIds'];
        final percentage = bucket['percentage'];
        if (bucket['id'] is! String ||
            (bucket['id'] as String).trim().isEmpty ||
            bucket['name'] is! String ||
            (bucket['name'] as String).trim().isEmpty ||
            (bucket['name'] as String).length > 40 ||
            percentage is! int ||
            percentage < 1 ||
            percentage > 100 ||
            (bucket['type'] != 'spending' && bucket['type'] != 'saving') ||
            ids is! List ||
            ids.isEmpty ||
            ids.any((id) => id is! String || !categoryIds.contains(id))) {
          throw const FormatException('Invalid budget plan bucket.');
        }
        percentageTotal += percentage;
        categoryCount += ids.length;
        referencedIds.addAll(ids.cast<String>());
      }
      if (percentageTotal != 100 ||
          categoryCount > 30 ||
          referencedIds.length !=
              buckets.fold<int>(
                0,
                (sum, item) =>
                    sum + ((item as Map)['categoryIds'] as List).length,
              )) {
        throw const FormatException(
            'Budget plan percentages or category mappings are invalid.');
      }
    }
  }

  void _validateV4(Map<String, dynamic> map) {
    _validateV3(map);
    final rawRules = map['recurringRules'];
    if (rawRules is! List) {
      throw const FormatException(
          'Schema v4 payload must contain recurringRules.');
    }
    final categories = (map['categories'] as List)
        .map((item) => (item as Map)['id'] as String)
        .toSet();
    final ids = <String>{};
    for (final item in rawRules) {
      if (item is! Map) {
        throw const FormatException('Corrupted recurring rule entry');
      }
      final rule = RecurringRule.fromJson(Map<String, dynamic>.from(item));
      if (!ids.add(rule.id)) {
        throw const FormatException('Duplicate recurring rule ID');
      }
      if (rule.type.name == 'expense' &&
          !categories.contains(rule.categoryId)) {
        throw const FormatException(
            'Recurring expense references an unknown category');
      }
      if (rule.type.name == 'income' && rule.categoryId != 'income') {
        throw const FormatException(
            'Recurring income must use the reserved income category');
      }
      if (rule.amountMinorUnits > MoneyUnits.maximumSafeMinorUnits) {
        throw const FormatException(
            'Recurring amount exceeds the supported limit');
      }
    }
    for (final item in map['transactions'] as List) {
      final row = item as Map;
      final ruleId = row['recurringRuleId'];
      final occurrenceDate = row['occurrenceDate'];
      if ((ruleId != null && (ruleId is! String || ruleId.trim().isEmpty)) ||
          (occurrenceDate != null &&
              (occurrenceDate is! String ||
                  !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(occurrenceDate) ||
                  DateTime.tryParse(occurrenceDate) == null)) ||
          ((ruleId == null) != (occurrenceDate == null))) {
        throw const FormatException('Invalid recurring transaction metadata');
      }
    }
  }

  void _validateV5(Map<String, dynamic> map) {
    _validateV4(map);
    final rawGoals = map['goals'];
    if (rawGoals is! List) {
      throw const FormatException('Schema v5 payload must contain goals.');
    }
    final goalIds = <String>{};
    for (final item in rawGoals) {
      if (item is! Map) {
        throw const FormatException('Corrupted goal entry');
      }
      final goal = Goal.fromJson(Map<String, dynamic>.from(item));
      if (!goalIds.add(goal.id)) {
        throw const FormatException('Duplicate goal ID');
      }
    }
    for (final item in map['transactions'] as List) {
      final row = item as Map;
      final goalId = row['goalId'];
      if (goalId != null &&
          (goalId is! String ||
              !goalIds.contains(goalId) ||
              row['type'] != 'expense')) {
        throw const FormatException('Transaction references an unknown goal');
      }
    }
  }

  BudgetStoredState _stateFromV5(Map<String, dynamic> map) => BudgetStoredState(
        categories: (map['categories'] as List)
            .map((item) =>
                BudgetCategory.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        transactions: (map['transactions'] as List)
            .map((item) => MoneyTransaction.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
        recurringRules: (map['recurringRules'] as List)
            .map((item) =>
                RecurringRule.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        goals: (map['goals'] as List)
            .map(
                (item) => Goal.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        settings: _normalizedSettings(map['settings']),
      );

  Future<void> _writePayload(Map<String, dynamic> payload) async {
    try {
      final ok = await _storage.setString(storageKey, jsonEncode(payload));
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
    await _storage.reload();
    final raw = _storage.getString(storageKey);
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final version = decoded['schemaVersion'] ?? 1;
        if (version is num && version > currentSchemaVersion) {
          throw StorageFailure(
            'Stored schema $version is newer than supported schema $currentSchemaVersion. This app will not write to it.',
          );
        }
      }
    }
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'categories': state.categories.map((e) => e.toJson()).toList(),
      'transactions': state.transactions.map((e) => e.toJson()).toList(),
      'recurringRules': state.recurringRules.map((e) => e.toJson()).toList(),
      'goals': state.goals.map((e) => e.toJson()).toList(),
      'settings': _normalizedSettings(state.settings),
    };
    _validateV5(payload);
    await _writePayload(payload);
  }
}
