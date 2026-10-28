import 'package:flutter/foundation.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';

@immutable
class BackupData {
  const BackupData({
    required this.version,
    required this.app,
    required this.exportedAt,
    required this.categories,
    required this.transactions,
  });

  final int version;
  final String app;
  final DateTime exportedAt;
  final List<BudgetCategory> categories;
  final List<MoneyTransaction> transactions;

  Map<String, dynamic> toJson() => {
        'version': version,
        'app': app,
        'exportedAt': exportedAt.toIso8601String(),
        'data': {
          'categories': categories.map((c) => c.toJson()).toList(),
          'transactions': transactions.map((t) => t.toJson()).toList(),
        },
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupData &&
          runtimeType == other.runtimeType &&
          version == other.version &&
          app == other.app &&
          listEquals(categories, other.categories) &&
          listEquals(transactions, other.transactions);

  @override
  int get hashCode =>
      Object.hash(version, app, Object.hashAll(categories), Object.hashAll(transactions));
}

