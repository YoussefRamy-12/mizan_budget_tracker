import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/csv_exporter.dart';

void main() {
  const food = BudgetCategory.minorUnits(
    id: 'food',
    name: 'Food, market',
    iconCode: 1,
    colorValue: 1,
    monthlyLimitMinorUnits: 0,
  );

  MoneyTransaction transaction({
    required String id,
    required int amount,
    required DateTime date,
    String note = '',
    String categoryId = 'food',
    String? recurringRuleId,
  }) =>
      MoneyTransaction.minorUnits(
        id: id,
        title: id,
        categoryId: categoryId,
        amountMinorUnits: amount,
        type: TxType.expense,
        date: date,
        note: note,
        recurringRuleId: recurringRuleId,
      );

  group('integer EGP amount formatting', () {
    final cases = <int, String>{
      0: '0.00',
      1: '0.01',
      99: '0.99',
      100: '1.00',
      123456: '1234.56',
      9007199254740991: '90071992547409.91',
    };
    for (final entry in cases.entries) {
      test(
        '${entry.key} piastres => ${entry.value} EGP',
        () {
          expect(
            CsvExporter.formatAmountMinorUnits(entry.key),
            entry.value,
          );
        },
      );
    }
  });

  test('quotes commas, double quotes, and embedded newlines', () {
    expect(
      CsvExporter.encodeField('Food, "market"\nsecond line'),
      '"Food, ""market""\nsecond line"',
    );
    expect(
      CsvExporter.encodeField('line one\r\nline two'),
      '"line one\r\nline two"',
    );
    expect(CsvExporter.encodeField('plain text'), 'plain text');
  });

  test('adds UTF-8 BOM and uses CRLF for every record boundary', () {
    final result = CsvExporter.exportTransactions(
      transactions: [
        transaction(
          id: 'a',
          amount: 1,
          date: DateTime(2026, 1, 2),
        ),
      ],
      categories: const [food],
      now: DateTime(2026, 1, 2),
    );
    final csv = result.content!;
    expect(
      csv.startsWith(
        '\uFEFFdate,type,amount_egp,category,note,recurring,goal\r\n',
      ),
      isTrue,
    );
    expect(csv.endsWith('\r\n'), isTrue);
    expect(RegExp(r'(?<!\r)\n').hasMatch(csv), isFalse);
    expect(result.rowCount, 1);
  });

  test('protects every requested spreadsheet formula prefix', () {
    const dangerous = [
      '=1+1',
      '+SUM(A1:A2)',
      '-1+2',
      '@SUM(A1)',
      '\t=1',
      '\r=1',
    ];
    for (final value in dangerous) {
      expect(CsvExporter.protectSpreadsheetText(value), "'$value");
    }
    expect(CsvExporter.protectSpreadsheetText('ordinary'), 'ordinary');
  });

  test('applies text protection and CSV quoting to category and note fields',
      () {
    final result = CsvExporter.exportTransactions(
      transactions: [
        transaction(
          id: 'formula',
          amount: 100,
          date: DateTime(2026, 1, 2),
          note: '=HYPERLINK("x","y"),memo',
        ),
      ],
      categories: const [
        BudgetCategory.minorUnits(
          id: 'food',
          name: '+Food, dining',
          iconCode: 1,
          colorValue: 1,
          monthlyLimitMinorUnits: 0,
        ),
      ],
      now: DateTime(2026, 1, 2),
    );
    expect(result.content, contains('"\'+Food, dining"'));
    expect(result.content, contains('"\'=HYPERLINK(""x"",""y""),memo"'));
  });


  test('appends protected goal name after recurring column', () {
    final goal = Goal(
      id: 'g1',
      name: '=HYPERLINK("x","goal"), fund',
      targetPiastres: 10000,
      categoryId: 'food',
      createdAt: DateTime(2026, 1, 1),
    );
    final linked = transaction(
      id: 'linked',
      amount: 250,
      date: DateTime(2026, 1, 2),
    ).copyWith(goalId: goal.id);
    final result = CsvExporter.exportTransactions(
      transactions: [linked],
      categories: const [food],
      goals: [goal],
      now: DateTime(2026, 1, 2),
    );
    expect(
      result.content,
      contains('yes,"\'=HYPERLINK(""x"",""goal""), fund"'),
    );
    expect(CsvExporter.headers.last, 'goal');
  });

  test('custom date range includes both boundaries and sorts ascending', () {
    final rows = [
      transaction(
        id: 'later',
        amount: 200,
        date: DateTime(2026, 2, 10),
      ),
      transaction(
        id: 'end',
        amount: 200,
        date: DateTime(2026, 2, 5, 23, 59),
      ),
      transaction(
        id: 'start',
        amount: 200,
        date: DateTime(2026, 2, 1),
      ),
      transaction(
        id: 'before',
        amount: 200,
        date: DateTime(2026, 1, 31),
      ),
    ];
    final filtered = CsvExporter.filterAndSortTransactions(
      transactions: rows,
      filter: CsvExportFilter(
        preset: CsvDateFilterPreset.custom,
        startDate: DateTime(2026, 2, 1),
        endDate: DateTime(2026, 2, 5),
      ),
      now: DateTime(2026, 2, 15),
    );
    expect(filtered.map((row) => row.id), ['start', 'end']);
  });

  test('this month and trailing three-month date boundaries are inclusive', () {
    final rows = [
      transaction(
        id: 'month-start',
        amount: 1,
        date: DateTime(2026, 12, 1),
      ),
      transaction(
        id: 'month-end',
        amount: 1,
        date: DateTime(2026, 12, 31),
      ),
      transaction(
        id: 'nov',
        amount: 1,
        date: DateTime(2026, 11, 30),
      ),
      transaction(
        id: 'sep-start',
        amount: 1,
        date: DateTime(2026, 9, 3),
      ),
      transaction(
        id: 'sep-before',
        amount: 1,
        date: DateTime(2026, 9, 2),
      ),
    ];
    final month = CsvExporter.filterAndSortTransactions(
      transactions: rows,
      filter: const CsvExportFilter(
        preset: CsvDateFilterPreset.thisMonth,
      ),
      now: DateTime(2026, 12, 15),
    );
    expect(month.map((row) => row.id), ['month-start', 'month-end']);

    final trailing = CsvExporter.filterAndSortTransactions(
      transactions: rows,
      filter: const CsvExportFilter(
        preset: CsvDateFilterPreset.lastThreeMonths,
      ),
      now: DateTime(2026, 12, 3),
    );
    expect(
      trailing.map((row) => row.id),
      ['sep-start', 'nov', 'month-start'],
    );
  });

  test('rejects incomplete custom date ranges', () {
    expect(
      () => CsvExporter.filterAndSortTransactions(
        transactions: [],
        filter: const CsvExportFilter(
          preset: CsvDateFilterPreset.custom,
        ),
        now: DateTime(2026, 1, 1),
      ),
      throwsArgumentError,
    );
  });

  test('returns no content when the filtered result is empty', () {
    final result = CsvExporter.exportTransactions(
      transactions: [],
      categories: const [],
      now: DateTime(2026, 1, 1),
    );
    expect(result.rowCount, 0);
    expect(result.content, isNull);
  });

  test('marks recurring transactions and resolves category names', () {
    final result = CsvExporter.exportTransactions(
      transactions: [
        transaction(
          id: 'recurring',
          amount: 250,
          date: DateTime(2026, 1, 2),
          recurringRuleId: 'rule-1',
        ),
      ],
      categories: const [food],
      now: DateTime(2026, 1, 2),
    );
    expect(
      result.content,
      contains('2026-01-02,expense,2.50,"Food, market",,yes'),
    );
  });
}
