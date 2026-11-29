import 'dart:convert';
import '../../../../core/errors/failures.dart';
import '../../../../core/money/money_units.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../entities/backup_data.dart';

abstract final class BackupParser {
  static const int currentVersion = BackupData.currentVersion;
  static const String appIdentifier = 'mizan';
  static const String incomeCategoryId = 'income';

  static BackupData parseAndValidate(String jsonString) {
    if (jsonString.trim().isEmpty) throw const ValidationFailure('Backup data is empty');
    final dynamic decoded;
    try { decoded = jsonDecode(jsonString); }
    catch (error) { throw ValidationFailure('Invalid JSON format: $error'); }
    if (decoded is! Map) throw const ValidationFailure('Backup data must be a JSON object');
    final map = Map<String, dynamic>.from(decoded);
    int sourceVersion;
    String app = appIdentifier;
    DateTime exportedAt = DateTime.now();
    Map<String, dynamic> data;
    if (map.containsKey('version') && map.containsKey('data')) {
      final version = map['version'];
      if (version is! int || (version != 1 && version != currentVersion)) {
        throw ValidationFailure('Unsupported backup version: $version. Supported versions are 1 and $currentVersion.');
      }
      sourceVersion = version;
      final appValue = map['app'] as String? ?? appIdentifier;
      if (appValue != appIdentifier) throw ValidationFailure('Incompatible backup application identifier: "$appValue".');
      app = appValue;
      exportedAt = DateTime.tryParse(map['exportedAt'] as String? ?? '') ?? DateTime.now();
      if (map['data'] is! Map) throw const ValidationFailure('Backup "data" section must be a JSON object');
      data = Map<String, dynamic>.from(map['data'] as Map);
    } else if (map.containsKey('categories') && map.containsKey('transactions')) {
      sourceVersion = 1;
      data = map;
    } else {
      throw const ValidationFailure('Unrecognized backup format');
    }
    if (data['categories'] is! List || data['transactions'] is! List) {
      throw const ValidationFailure('Backup must contain categories and transactions lists');
    }

    final categories = <BudgetCategory>[];
    final categoryIds = <String>{};
    final rawCategories = data['categories'] as List;
    for (var i = 0; i < rawCategories.length; i++) {
      final item = rawCategories[i];
      if (item is! Map) throw ValidationFailure('Category at index $i is not a valid object');
      final row = Map<String, dynamic>.from(item);
      final id = row['id'];
      final name = row['name'];
      final limit = row['monthlyLimit'] ?? 0;
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure('Category at index $i is missing a valid non-empty "id"');
      }
      if (!categoryIds.add(id)) throw ValidationFailure('Duplicate category ID "$id" in backup');
      if (name is! String || name.trim().isEmpty) {
        throw ValidationFailure('Category "$id" is missing a valid non-empty "name"');
      }
      if (limit is! num) throw ValidationFailure('Category "$id" has an invalid "monthlyLimit" (must be numeric)');
      if (limit < 0) throw ValidationFailure('Category "$id" has a negative "monthlyLimit"');
      row['monthlyLimit'] = sourceVersion == 1
          ? MoneyUnits.fromLegacyJsonNumber(limit)
          : _requireInt(limit, 'Category "$id" monthlyLimit');
      categories.add(BudgetCategory.fromJson(row));
    }

    final transactions = <MoneyTransaction>[];
    final transactionIds = <String>{};
    final rawTransactions = data['transactions'] as List;
    for (var i = 0; i < rawTransactions.length; i++) {
      final item = rawTransactions[i];
      if (item is! Map) throw ValidationFailure('Transaction at index $i is not a valid object');
      final row = Map<String, dynamic>.from(item);
      final id = row['id'];
      final amount = row['amount'];
      final type = row['type'];
      final date = row['date'];
      final categoryId = row['categoryId'];
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure('Transaction at index $i is missing a valid non-empty "id"');
      }
      if (!transactionIds.add(id)) throw ValidationFailure('Duplicate transaction ID "$id" in backup');
      if (amount is! num || amount <= 0) {
        throw ValidationFailure('Transaction "$id" has an invalid amount (must be a positive number)');
      }
      if (type != 'income' && type != 'expense') {
        throw ValidationFailure('Transaction "$id" has an invalid type: "$type"');
      }
      if (date is! String || DateTime.tryParse(date) == null) {
        throw ValidationFailure('Transaction "$id" has an invalid or unparseable date: "$date"');
      }
      if (categoryId is! String || categoryId.trim().isEmpty) {
        throw ValidationFailure('Transaction "$id" is missing a valid non-empty "categoryId"');
      }
      if (type == 'expense' && !categoryIds.contains(categoryId)) {
        throw ValidationFailure('Expense transaction "$id" references unknown category "$categoryId"');
      }
      if (type == 'income' && categoryId != incomeCategoryId) {
        throw ValidationFailure('Income transaction "$id" must use the "income" category');
      }
      row['amount'] = sourceVersion == 1
          ? MoneyUnits.fromLegacyJsonNumber(amount)
          : _requireInt(amount, 'Transaction "$id" amount');
      transactions.add(MoneyTransaction.fromJson(row));
    }
    return BackupData(version: sourceVersion, app: app, exportedAt: exportedAt,
      categories: categories, transactions: transactions);
  }

  static int _requireInt(num value, String field) {
    if (value is! int) throw ValidationFailure('$field must be integer piastres in backup v2');
    return value;
  }

  static String serializeBackup({required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions}) {
    final backup = BackupData(version: currentVersion, app: appIdentifier,
      exportedAt: DateTime.now(), categories: categories, transactions: transactions);
    return const JsonEncoder.withIndent('  ').convert(backup.toJson());
  }
}
