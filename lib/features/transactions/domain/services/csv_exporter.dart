import '../../../categories/domain/entities/budget_category.dart';
import '../../../goals/domain/entities/goal.dart';
import '../entities/money_transaction.dart';

enum CsvDateFilterPreset { allTime, thisMonth, lastThreeMonths, custom }

class CsvExportFilter {
  const CsvExportFilter({
    this.preset = CsvDateFilterPreset.allTime,
    this.startDate,
    this.endDate,
  });

  final CsvDateFilterPreset preset;
  final DateTime? startDate;
  final DateTime? endDate;
}

class CsvExportResult {
  const CsvExportResult({
    required this.rowCount,
    required this.content,
  });

  final int rowCount;
  final String? content;
}

abstract final class CsvExporter {
  static const headers = [
    'date',
    'type',
    'amount_egp',
    'category',
    'note',
    'recurring',
    'goal',
  ];

  static CsvExportResult exportTransactions({
    required List<MoneyTransaction> transactions,
    required List<BudgetCategory> categories,
    List<Goal> goals = const [],
    CsvExportFilter filter = const CsvExportFilter(),
    DateTime? now,
  }) {
    final rows = filterAndSortTransactions(
      transactions: transactions,
      filter: filter,
      now: now ?? DateTime.now(),
    );
    if (rows.isEmpty) {
      return const CsvExportResult(rowCount: 0, content: null);
    }

    final categoriesById = {
      for (final category in categories) category.id: category.name,
    };
    final goalsById = {for (final goal in goals) goal.id: goal.name};
    final lines = <String>[
      headers.map(encodeField).join(','),
      for (final transaction in rows)
        [
          formatDate(transaction.date),
          transaction.type.name,
          formatAmountMinorUnits(transaction.amountMinorUnits),
          protectSpreadsheetText(
            categoriesById[transaction.categoryId] ??
                (transaction.categoryId == 'income'
                    ? 'Income'
                    : transaction.categoryId),
          ),
          protectSpreadsheetText(transaction.note),
          transaction.recurringRuleId == null ? 'no' : 'yes',
          protectSpreadsheetText(
            transaction.goalId == null
                ? ''
                : goalsById[transaction.goalId] ?? '',
          ),
        ].map(encodeField).join(','),
    ];

    return CsvExportResult(
      rowCount: rows.length,
      content: '\uFEFF${lines.join('\r\n')}\r\n',
    );
  }

  static List<MoneyTransaction> filterAndSortTransactions({
    required List<MoneyTransaction> transactions,
    required CsvExportFilter filter,
    required DateTime now,
  }) {
    final range = _dateRange(filter, now);
    final filtered = transactions.where((transaction) {
      final date = _dateOnly(transaction.date);
      if (range.$1 != null && date.isBefore(range.$1!)) return false;
      if (range.$2 != null && date.isAfter(range.$2!)) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    return filtered;
  }

  static (DateTime?, DateTime?) _dateRange(
    CsvExportFilter filter,
    DateTime now,
  ) {
    final today = _dateOnly(now);
    switch (filter.preset) {
      case CsvDateFilterPreset.allTime:
        return (null, null);
      case CsvDateFilterPreset.thisMonth:
        return (
          DateTime(now.year, now.month),
          DateTime(now.year, now.month + 1, 0),
        );
      case CsvDateFilterPreset.lastThreeMonths:
        return (_subtractMonthsClamped(today, 3), today);
      case CsvDateFilterPreset.custom:
        final start =
            filter.startDate == null ? null : _dateOnly(filter.startDate!);
        final end = filter.endDate == null ? null : _dateOnly(filter.endDate!);
        if (start == null || end == null) {
          throw ArgumentError(
              'Both custom date range boundaries are required.');
        }
        if (end.isBefore(start)) {
          throw ArgumentError('The custom date range end precedes its start.');
        }
        return (start, end);
    }
  }

  static DateTime _subtractMonthsClamped(DateTime date, int months) {
    final monthIndex = date.year * 12 + date.month - 1 - months;
    final year = monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Formats integer piastres as EGP without floating-point arithmetic.
  static String formatAmountMinorUnits(int amountMinorUnits) {
    final negative = amountMinorUnits < 0;
    final absolute = amountMinorUnits.abs();
    final pounds = absolute ~/ 100;
    final piastres = (absolute % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$pounds.$piastres';
  }

  /// Neutralizes spreadsheet formulas before CSV quoting is applied.
  static String protectSpreadsheetText(String value) {
    if (value.isEmpty) return value;
    const dangerousPrefixes = ['=', '+', '-', '@', '\t', '\r'];
    return dangerousPrefixes.any(value.startsWith) ? "'$value" : value;
  }

  static String encodeField(String value) {
    final escaped = value.replaceAll('"', '""');
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\r') ||
        value.contains('\n')) {
      return '"$escaped"';
    }
    return escaped;
  }
}
