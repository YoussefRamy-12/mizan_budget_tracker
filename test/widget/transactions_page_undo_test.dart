import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:budget_glass/core/widgets/undo_snack_bar.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/pages/transactions_page.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

class _FakeCategoryNotifier extends CategoryListNotifier {
  @override
  Future<List<BudgetCategory>> build() async => [];
}

class _FakeTransactionNotifier extends TransactionListNotifier {
  _FakeTransactionNotifier(this.rows);

  final List<MoneyTransaction> rows;
  int restoreCalls = 0;

  @override
  Future<List<MoneyTransaction>> build() async => rows;

  @override
  Future<bool> deleteTransaction(String id) async {
    rows.removeWhere((transaction) => transaction.id == id);
    state = AsyncData(rows);
    return true;
  }

  @override
  Future<bool> restoreTransaction(MoneyTransaction transaction) async {
    restoreCalls++;
    rows.add(transaction);
    state = AsyncData(rows);
    return true;
  }
}

MoneyTransaction _transaction() => MoneyTransaction.minorUnits(
      id: 'transaction-undo-test',
      title: 'Lunch',
      categoryId: 'food',
      amountMinorUnits: 12500,
      type: TxType.expense,
      date: DateTime(2026, 12, 8),
    );

Widget _testHost(_FakeTransactionNotifier notifier) => ProviderScope(
      overrides: [
        categoryListNotifierProvider.overrideWith(_FakeCategoryNotifier.new),
        transactionListNotifierProvider.overrideWith(() => notifier),
      ],
      child: MaterialApp(
        theme: ThemeData(
          dialogTheme: const DialogThemeData(
            constraints: BoxConstraints(minWidth: 400, maxWidth: 600),
          ),
        ),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: TransactionsPage(dark: false),
          ),
        ),
      ),
    );

void _useDesktopViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _deleteTransaction(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete transaction'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Undo SnackBars reject durations shorter than five seconds',
      (tester) async {
    BuildContext? hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(
      () => showUndoSnackBar(
        hostContext!,
        content: const Text('Saved'),
        undoLabel: 'Undo',
        onUndo: () {},
        duration: const Duration(seconds: 4),
      ),
      throwsArgumentError,
    );
  });

  testWidgets('transaction delete Undo works immediately', (tester) async {
    _useDesktopViewport(tester);
    final notifier = _FakeTransactionNotifier([_transaction()]);
    await tester.pumpWidget(_testHost(notifier));

    await _deleteTransaction(tester);

    expect(notifier.rows, isEmpty);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(notifier.restoreCalls, 1);
    expect(notifier.rows, hasLength(1));
    expect(notifier.rows.single.id, 'transaction-undo-test');
  });

  testWidgets(
      'transaction delete Undo expires after six seconds and cannot restore transaction',
      (tester) async {
    _useDesktopViewport(tester);
    final notifier = _FakeTransactionNotifier([_transaction()]);
    await tester.pumpWidget(_testHost(notifier));

    await _deleteTransaction(tester);

    expect(notifier.rows, isEmpty);
    expect(find.text('Undo'), findsOneWidget);

    await tester.pump();
    await tester.pump(const Duration(seconds: 6, milliseconds: 1));

    expect(find.text('Undo'), findsNothing);
    expect(notifier.restoreCalls, 0);
    expect(notifier.rows, isEmpty);
  });
}
