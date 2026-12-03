import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/csv_export_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({SharedPreferences prefs, SharedPreferencesBudgetDataSource storage})>
      prepare({bool withTransaction = true}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final initial = await storage.loadState();
    await storage.saveState(
      initial.copyWith(
        categories: const [
          BudgetCategory.minorUnits(
            id: 'food',
            name: 'Food',
            iconCode: 1,
            colorValue: 1,
            monthlyLimitMinorUnits: 0,
          ),
        ],
        transactions: withTransaction
            ? [
                MoneyTransaction.minorUnits(
                  id: 'tx-1',
                  title: 'Lunch',
                  categoryId: 'food',
                  amountMinorUnits: 1250,
                  type: TxType.expense,
                  date: DateTime(2026, 12, 2),
                  note: 'Work meal',
                ),
              ]
            : [],
      ),
    );
    return (prefs: prefs, storage: storage);
  }

  testWidgets('export dialog downloads the generated CSV', (tester) async {
    final setup = await prepare();
    final downloads = <({String fileName, String content})>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(setup.prefs),
          budgetStorageDataSourceProvider.overrideWithValue(setup.storage),
          csvDownloadCallbackProvider.overrideWithValue(({
            required String fileName,
            required String content,
          }) async {
            downloads.add((fileName: fileName, content: content));
          }),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => CsvExportDialog.show(context),
                child: const Text('Open CSV export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open CSV export'));
    await tester.pumpAndSettle();
    expect(find.text('Export transactions'), findsOneWidget);
    await tester.tap(find.text('Download CSV'));
    await tester.pumpAndSettle();

    expect(downloads, hasLength(1));
    expect(downloads.single.fileName, endsWith('.csv'));
    expect(downloads.single.content, startsWith('\uFEFF'));
    expect(
      downloads.single.content,
      contains('2026-12-02,expense,12.50,Food,Work meal,no'),
    );
    final stored = await setup.storage.loadState();
    expect(stored.settings['lastBackupExportedAt'], isNull);
  });

  testWidgets('empty export shows a message and does not download',
      (tester) async {
    final setup = await prepare(withTransaction: false);
    var downloadCount = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(setup.prefs),
          budgetStorageDataSourceProvider.overrideWithValue(setup.storage),
          csvDownloadCallbackProvider.overrideWithValue(({
            required String fileName,
            required String content,
          }) async {
            downloadCount++;
          }),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => CsvExportDialog.show(context),
                child: const Text('Open CSV export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open CSV export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download CSV'));
    await tester.pumpAndSettle();

    expect(
      find.text('No transactions match this date range.'),
      findsOneWidget,
    );
    expect(downloadCount, 0);
  });
}
