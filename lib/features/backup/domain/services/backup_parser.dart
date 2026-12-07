import 'dart:convert';

import '../../../../core/errors/failures.dart';
import '../../../../core/money/money_units.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/validation/transaction_validator.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';
import '../../../goals/domain/entities/goal.dart';
import '../entities/backup_data.dart';

abstract final class BackupParser {
  static const int currentVersion = BackupData.currentVersion;
  static const String appIdentifier = 'mizan';
  static const String incomeCategoryId = 'income';

  static const int maximumFileSizeBytes = 10 * 1024 * 1024;
  static const int maximumRecordCount = 50000;
  // Category limits use the largest exactly representable integer in JS/web.
  static const int maximumCategoryLimitMinorUnits =
      MoneyUnits.maximumSafeMinorUnits;

  static BackupData parseAndValidate(
    String jsonString, {
    bool enforceImportLimits = true,
  }) {
    if (jsonString.trim().isEmpty) {
      throw const ValidationFailure('Backup data is empty.');
    }
    if (enforceImportLimits &&
        utf8.encode(jsonString).length > maximumFileSizeBytes) {
      throw const ValidationFailure(
        'Backup file is too large. Maximum supported size is 10 MB.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (error) {
      throw ValidationFailure('Invalid JSON format: $error');
    }
    if (decoded is! Map) {
      throw const ValidationFailure('Backup data must be a JSON object.');
    }

    final map = Map<String, dynamic>.from(decoded);
    int sourceVersion;
    String app = appIdentifier;
    DateTime exportedAt = DateTime.now();
    Map<String, dynamic> data;

    if (map.containsKey('version') && map.containsKey('data')) {
      final version = map['version'];
      if (version is! int ||
          (version != 1 &&
              version != 2 &&
              version != 3 &&
              version != 4 &&
              version != currentVersion)) {
        throw ValidationFailure(
          'Unsupported backup version: $version. Supported versions are 1 through $currentVersion.',
        );
      }
      sourceVersion = version;
      final appValue = map['app'] as String? ?? appIdentifier;
      if (appValue != appIdentifier) {
        throw ValidationFailure(
          'Incompatible backup application identifier: "$appValue".',
        );
      }
      app = appValue;
      exportedAt = DateTime.tryParse(map['exportedAt'] as String? ?? '') ??
          DateTime.now();
      if (map['data'] is! Map) {
        throw const ValidationFailure(
          'Backup "data" section must be a JSON object.',
        );
      }
      data = Map<String, dynamic>.from(map['data'] as Map);
    } else if (map.containsKey('categories') &&
        map.containsKey('transactions')) {
      sourceVersion = 1;
      data = map;
    } else {
      throw const ValidationFailure('Unrecognized backup format.');
    }

    if (data['categories'] is! List || data['transactions'] is! List) {
      throw const ValidationFailure(
        'Backup must contain categories and transactions lists.',
      );
    }

    final rawCategories = data['categories'] as List;
    final rawTransactions = data['transactions'] as List;
    if (enforceImportLimits &&
        rawCategories.length +
                rawTransactions.length +
                ((data['recurringRules'] is List)
                    ? (data['recurringRules'] as List).length
                    : 0) +
                ((data['goals'] is List) ? (data['goals'] as List).length : 0) >
            maximumRecordCount) {
      throw const ValidationFailure(
        'This backup contains too many records. Maximum supported is 50,000 records.',
      );
    }

    final categories = <BudgetCategory>[];
    final categoryIds = <String>{};
    for (var i = 0; i < rawCategories.length; i++) {
      final item = rawCategories[i];
      if (item is! Map) {
        throw ValidationFailure('Category at index $i is not a valid object.');
      }
      final row = Map<String, dynamic>.from(item);
      final id = row['id'];
      final name = row['name'];
      final limit = row['monthlyLimit'] ?? 0;
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure(
          'Category at index $i is missing a valid non-empty "id".',
        );
      }
      if (!categoryIds.add(id)) {
        throw ValidationFailure('Duplicate category ID "$id" in backup.');
      }
      if (name is! String || name.trim().isEmpty) {
        throw ValidationFailure(
          'Category "$id" is missing a valid non-empty "name".',
        );
      }
      if (limit is! num) {
        throw ValidationFailure(
          'Category "$id" has an invalid "monthlyLimit" (must be numeric).',
        );
      }
      if (limit < 0) {
        throw ValidationFailure(
          'Category "$id" has a negative "monthlyLimit".',
        );
      }

      final limitMinorUnits = sourceVersion == 1
          ? _convertLegacyAmount(limit, 'Category "$id" monthlyLimit')
          : _requireInt(
              limit,
              'Category "$id" monthlyLimit',
              enforceMaximum: enforceImportLimits,
            );
      if (enforceImportLimits &&
          limitMinorUnits > maximumCategoryLimitMinorUnits) {
        throw ValidationFailure(
          'Category "$id" monthly limit exceeds the maximum supported value.',
        );
      }
      row['monthlyLimit'] = limitMinorUnits;
      categories.add(BudgetCategory.fromJson(row));
    }

    if (categories.isEmpty && enforceImportLimits) {
      throw const ValidationFailure(
        'A backup must contain at least one budget category to complete setup.',
      );
    }

    final transactions = <MoneyTransaction>[];
    final transactionIds = <String>{};
    for (var i = 0; i < rawTransactions.length; i++) {
      final item = rawTransactions[i];
      if (item is! Map) {
        throw ValidationFailure(
          'Transaction at index $i is not a valid object.',
        );
      }
      final row = Map<String, dynamic>.from(item);
      final id = row['id'];
      final amount = row['amount'];
      final type = row['type'];
      final date = row['date'];
      final categoryId = row['categoryId'];
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure(
          'Transaction at index $i is missing a valid non-empty "id".',
        );
      }
      if (!transactionIds.add(id)) {
        throw ValidationFailure('Duplicate transaction ID "$id" in backup.');
      }
      if (amount is! num || amount <= 0) {
        throw ValidationFailure(
          'Transaction "$id" has an invalid amount (must be a positive number).',
        );
      }
      if (type != 'income' && type != 'expense') {
        throw ValidationFailure(
          'Transaction "$id" has an invalid type: "$type".',
        );
      }
      if (date is! String || DateTime.tryParse(date) == null) {
        throw ValidationFailure(
          'Transaction "$id" has an invalid or unparseable date: "$date".',
        );
      }
      if (categoryId is! String || categoryId.trim().isEmpty) {
        throw ValidationFailure(
          'Transaction "$id" is missing a valid non-empty "categoryId".',
        );
      }
      if (type == 'expense' && !categoryIds.contains(categoryId)) {
        throw ValidationFailure(
          'Expense transaction "$id" references unknown category "$categoryId".',
        );
      }
      if (type == 'income' && categoryId != incomeCategoryId) {
        throw ValidationFailure(
          'Income transaction "$id" must use the "income" category.',
        );
      }

      final amountMinorUnits = sourceVersion == 1
          ? _convertLegacyAmount(amount, 'Transaction "$id" amount')
          : _requireInt(
              amount,
              'Transaction "$id" amount',
              enforceMaximum: enforceImportLimits,
            );
      if (amountMinorUnits <= 0) {
        throw ValidationFailure(
          'Transaction "$id" amount must be greater than zero.',
        );
      }
      if (enforceImportLimits &&
          amountMinorUnits > TransactionValidator.maximumAmountMinorUnits) {
        throw ValidationFailure(
          'Transaction "$id" exceeds the maximum allowed amount.',
        );
      }
      row['amount'] = amountMinorUnits;
      if (sourceVersion < 5) row['goalId'] = null;
      final goalId = row['goalId'];
      if (sourceVersion == 5 &&
          goalId != null &&
          (goalId is! String || goalId.trim().isEmpty || type != 'expense')) {
        throw ValidationFailure('Transaction "$id" has an invalid goalId.');
      }
      transactions.add(MoneyTransaction.fromJson(row));
    }

    if ((sourceVersion >= 3) && data['settings'] is! Map) {
      throw const ValidationFailure(
          'Backup v3, v4, or v5 must contain a settings object.');
    }
    final importedSettings = data['settings'] is Map
        ? Map<String, dynamic>.from(data['settings'] as Map)
        : <String, dynamic>{
            'setupCompleted': true,
            'setupStep': 'finish',
            'monthlyIncomeMinor': 0,
            'currency': 'EGP',
            'plan': null,
            'draft': null,
          };
    if (importedSettings['setupCompleted'] is! bool ||
        importedSettings['monthlyIncomeMinor'] is! int ||
        (importedSettings['monthlyIncomeMinor'] as int) < 0 ||
        (importedSettings['setupStep'] is! String) ||
        importedSettings['currency'] != 'EGP' ||
        (importedSettings['plan'] != null &&
            importedSettings['plan'] is! Map) ||
        (importedSettings['draft'] != null &&
            importedSettings['draft'] is! Map)) {
      throw const ValidationFailure('Backup contains invalid setup settings.');
    }
    // Restoring a valid backup completes first-launch setup. Legacy backup
    // formats have no settings and are treated as existing local datasets.
    importedSettings['setupCompleted'] = true;
    importedSettings['setupStep'] = 'finish';
    importedSettings['currency'] = 'EGP';
    importedSettings['draft'] = null;
    final recurringRules = <RecurringRule>[];
    if (sourceVersion >= 4) {
      final rawRules = data['recurringRules'];
      if (rawRules is! List) {
        throw const ValidationFailure(
            'Backup v4 or v5 must contain recurringRules.');
      }
      final ruleIds = <String>{};
      for (var i = 0; i < rawRules.length; i++) {
        final item = rawRules[i];
        if (item is! Map) {
          throw ValidationFailure('Recurring rule at index $i is invalid.');
        }
        final rule = RecurringRule.fromJson(Map<String, dynamic>.from(item));
        if (rule.amountMinorUnits > MoneyUnits.maximumSafeMinorUnits) {
          throw ValidationFailure(
              'Recurring rule "${rule.id}" amount exceeds the supported value.');
        }
        if (!ruleIds.add(rule.id)) {
          throw ValidationFailure(
              'Duplicate recurring rule ID "${rule.id}" in backup.');
        }
        if (rule.type.name == 'expense' &&
            !categoryIds.contains(rule.categoryId)) {
          throw ValidationFailure(
              'Recurring rule "${rule.id}" references an unknown category.');
        }
        if (rule.type.name == 'income' && rule.categoryId != incomeCategoryId) {
          throw ValidationFailure(
              'Recurring income "${rule.id}" must use the income category.');
        }
        recurringRules.add(rule);
      }
    }

    final goals = <Goal>[];
    if (sourceVersion == 5) {
      final rawGoals = data['goals'];
      if (rawGoals is! List) {
        throw const ValidationFailure('Backup v5 must contain goals.');
      }
      final goalIds = <String>{};
      for (var i = 0; i < rawGoals.length; i++) {
        final item = rawGoals[i];
        if (item is! Map) {
          throw ValidationFailure('Goal at index $i is invalid.');
        }
        final Goal goal;
        try {
          goal = Goal.fromJson(Map<String, dynamic>.from(item));
        } on FormatException catch (error) {
          throw ValidationFailure(
              'Goal at index $i is invalid: ${error.message}');
        }
        if (!goalIds.add(goal.id)) {
          throw ValidationFailure('Duplicate goal ID "${goal.id}" in backup.');
        }
        goals.add(goal);
      }
      for (final transaction in transactions) {
        if (transaction.goalId != null &&
            !goalIds.contains(transaction.goalId)) {
          throw ValidationFailure(
              'Transaction "${transaction.id}" references an unknown goal.');
        }
      }
    } else {
      for (final transaction in transactions) {
        if (transaction.goalId != null) {
          throw const ValidationFailure(
              'Legacy backups cannot contain goal-linked transactions.');
        }
      }
    }
    return BackupData(
      version: sourceVersion,
      app: app,
      exportedAt: exportedAt,
      categories: categories,
      transactions: transactions,
      recurringRules: recurringRules,
      goals: goals,
      settings: importedSettings,
    );
  }

  static int _convertLegacyAmount(num value, String field) {
    try {
      return MoneyUnits.fromLegacyJsonNumber(value);
    } on RangeError {
      throw ValidationFailure('$field exceeds the maximum supported value.');
    } on FormatException {
      throw ValidationFailure('$field is not a valid monetary value.');
    }
  }

  static int _requireInt(
    num value,
    String field, {
    bool enforceMaximum = true,
  }) {
    if (value is! int) {
      throw ValidationFailure(
        '$field must be integer piastres in backup v2 through v5.',
      );
    }
    if (enforceMaximum &&
        (value < 0 || value > MoneyUnits.maximumSafeMinorUnits)) {
      throw ValidationFailure('$field exceeds the maximum supported value.');
    }
    return value;
  }

  static String serializeBackup({
    required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions,
    List<RecurringRule> recurringRules = const [],
    List<Goal> goals = const [],
    Map<String, dynamic> settings = const {
      'setupCompleted': true,
      'setupStep': 'finish',
      'monthlyIncomeMinor': 0,
      'currency': 'EGP',
      'plan': null,
      'draft': null,
    },
  }) {
    final backup = BackupData(
      version: currentVersion,
      app: appIdentifier,
      exportedAt: DateTime.now(),
      categories: categories,
      transactions: transactions,
      recurringRules: recurringRules,
      goals: goals,
      settings: settings,
    );
    return const JsonEncoder.withIndent('  ').convert(backup.toJson());
  }
}
