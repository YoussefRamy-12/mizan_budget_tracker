import 'package:flutter/foundation.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../recurring/domain/entities/recurring_rule.dart';

@immutable
class BackupData {
  static const int currentVersion = 4;

  const BackupData({
    required this.version,
    required this.app,
    required this.exportedAt,
    required this.categories,
    required this.transactions,
    this.recurringRules = const [],
    this.settings = const {},
  });

  /// Source format version. Imported v1 backups retain version 1 in memory;
  /// newly generated backups always use [currentVersion].
  final int version;
  final String app;
  final DateTime exportedAt;
  final List<BudgetCategory> categories;
  final List<MoneyTransaction> transactions;
  final List<RecurringRule> recurringRules;
  final Map<String, dynamic> settings;

  Map<String, dynamic> toJson() => {
        'version': currentVersion,
        'app': app,
        'exportedAt': exportedAt.toIso8601String(),
        'data': {
          'categories': categories.map((c) => c.toJson()).toList(),
          'transactions': transactions.map((t) => t.toJson()).toList(),
          'recurringRules': recurringRules.map((r) => r.toJson()).toList(),
          'settings': settings,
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
          listEquals(transactions, other.transactions) &&
          listEquals(recurringRules, other.recurringRules) &&
          mapEquals(settings, other.settings);

  @override
  int get hashCode => Object.hash(version, app, Object.hashAll(categories),
      Object.hashAll(transactions), Object.hashAll(recurringRules), settings);
}
