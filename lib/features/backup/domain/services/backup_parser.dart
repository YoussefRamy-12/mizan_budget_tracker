import 'dart:convert';
import '../../../../core/errors/failures.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../entities/backup_data.dart';

abstract final class BackupParser {
  static const int currentVersion = 1;
  static const String appIdentifier = 'mizan';
  static const String incomeCategoryId = 'income';

  static BackupData parseAndValidate(String jsonString) {
    if (jsonString.trim().isEmpty) {
      throw const ValidationFailure('Backup data is empty');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (e) {
      throw ValidationFailure('Invalid JSON format: ${e.toString()}');
    }

    if (decoded is! Map<String, dynamic> && decoded is! Map) {
      throw const ValidationFailure('Backup data must be a JSON object');
    }

    final map = Map<String, dynamic>.from(decoded as Map);

    final int version;
    final String app;
    final DateTime exportedAt;
    final List<dynamic> rawCategories;
    final List<dynamic> rawTransactions;

    if (map.containsKey('version') && map.containsKey('data')) {
      final v = map['version'];
      if (v is! int || v != currentVersion) {
        throw ValidationFailure(
            'Unsupported backup version: $v. Supported version is $currentVersion.');
      }
      version = v;

      final appVal = map['app'] as String? ?? appIdentifier;
      if (appVal != appIdentifier) {
        throw ValidationFailure(
            'Incompatible backup application identifier: "$appVal" (expected "$appIdentifier").');
      }
      app = appVal;

      final exp = map['exportedAt'] as String?;
      exportedAt =
          (exp != null ? DateTime.tryParse(exp) : null) ?? DateTime.now();

      final data = map['data'];
      if (data is! Map) {
        throw const ValidationFailure(
            'Backup "data" section must be a JSON object');
      }
      final dataMap = Map<String, dynamic>.from(data);

      if (dataMap['categories'] is! List) {
        throw const ValidationFailure(
            'Backup data is missing a valid "categories" list');
      }
      if (dataMap['transactions'] is! List) {
        throw const ValidationFailure(
            'Backup data is missing a valid "transactions" list');
      }

      rawCategories = dataMap['categories'] as List;
      rawTransactions = dataMap['transactions'] as List;
    } else if (map.containsKey('categories') &&
        map.containsKey('transactions')) {
      // Legacy unversioned storage payload.
      version = 1;
      app = appIdentifier;
      exportedAt = DateTime.now();

      if (map['categories'] is! List) {
        throw const ValidationFailure(
            'Backup data is missing a valid "categories" list');
      }
      if (map['transactions'] is! List) {
        throw const ValidationFailure(
            'Backup data is missing a valid "transactions" list');
      }

      rawCategories = map['categories'] as List;
      rawTransactions = map['transactions'] as List;
    } else {
      throw const ValidationFailure(
          'Unrecognized backup format. Expected "data" object or "categories" and "transactions" lists.');
    }

    final categories = <BudgetCategory>[];
    final categoryIds = <String>{};
    for (int i = 0; i < rawCategories.length; i++) {
      final item = rawCategories[i];
      if (item is! Map) {
        throw ValidationFailure('Category at index $i is not a valid object');
      }
      final catMap = Map<String, dynamic>.from(item);
      final id = catMap['id'];
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure(
            'Category at index $i is missing a valid non-empty "id"');
      }
      if (!categoryIds.add(id)) {
        throw ValidationFailure('Duplicate category ID "$id" in backup');
      }

      final name = catMap['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ValidationFailure(
            'Category "$id" is missing a valid non-empty "name"');
      }
      final limit = catMap['monthlyLimit'];
      if (limit != null && limit is! num) {
        throw ValidationFailure(
            'Category "$id" has an invalid "monthlyLimit" (must be numeric)');
      }
      if (limit is num && limit < 0) {
        throw ValidationFailure('Category "$id" has a negative "monthlyLimit"');
      }

      categories.add(BudgetCategory.fromJson(catMap));
    }

    final transactions = <MoneyTransaction>[];
    final transactionIds = <String>{};
    for (int i = 0; i < rawTransactions.length; i++) {
      final item = rawTransactions[i];
      if (item is! Map) {
        throw ValidationFailure(
            'Transaction at index $i is not a valid object');
      }
      final txMap = Map<String, dynamic>.from(item);
      final id = txMap['id'];
      if (id is! String || id.trim().isEmpty) {
        throw ValidationFailure(
            'Transaction at index $i is missing a valid non-empty "id"');
      }
      if (!transactionIds.add(id)) {
        throw ValidationFailure('Duplicate transaction ID "$id" in backup');
      }

      final amount = txMap['amount'];
      if (amount is! num || amount <= 0) {
        throw ValidationFailure(
            'Transaction "$id" has an invalid amount (must be a positive number)');
      }
      final type = txMap['type'];
      if (type != 'expense' && type != 'income') {
        throw ValidationFailure('Transaction "$id" has an invalid type: "$type"');
      }
      final dateStr = txMap['date'];
      if (dateStr is! String || DateTime.tryParse(dateStr) == null) {
        throw ValidationFailure(
            'Transaction "$id" has an invalid or unparseable date: "$dateStr"');
      }

      final categoryId = txMap['categoryId'];
      if (categoryId is! String || categoryId.trim().isEmpty) {
        throw ValidationFailure(
            'Transaction "$id" is missing a valid non-empty "categoryId"');
      }
      if (type == 'expense' && !categoryIds.contains(categoryId)) {
        throw ValidationFailure(
            'Expense transaction "$id" references unknown category "$categoryId"');
      }
      if (type == 'income' && categoryId != incomeCategoryId) {
        throw ValidationFailure(
            'Income transaction "$id" must use the "$incomeCategoryId" category');
      }

      transactions.add(MoneyTransaction.fromJson(txMap));
    }

    return BackupData(
      version: version,
      app: app,
      exportedAt: exportedAt,
      categories: categories,
      transactions: transactions,
    );
  }

  static String serializeBackup({
    required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions,
  }) {
    final backup = BackupData(
      version: currentVersion,
      app: appIdentifier,
      exportedAt: DateTime.now(),
      categories: categories,
      transactions: transactions,
    );
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(backup.toJson());
  }
}
