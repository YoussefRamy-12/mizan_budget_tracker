import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/add_transaction_dialog.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/quick_add_sheet.dart';
import 'package:budget_glass/features/transactions/presentation/providers/quick_add_providers.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

final categories = [
  BudgetCategory.minorUnits(
    id: 'food',
    name: 'Food',
    iconCode: Icons.restaurant.codePoint,
    colorValue: 0xFF008577,
    monthlyLimitMinorUnits: 100000,
  ),
];

class FakeCategories extends CategoryListNotifier {
  @override
  Future<List<BudgetCategory>> build() async => categories;
}

class FakeTransactions extends TransactionListNotifier {
  FakeTransactions([List<MoneyTransaction>? initial]) {
    saved.addAll(initial ?? []);
  }

  final List<MoneyTransaction> saved = [];

  @override
  Future<List<MoneyTransaction>> build() async => saved;

  @override
  Future<bool> addTransaction({
    required TxType type,
    required String? categoryId,
    required int amountMinorUnits,
    required String title,
    String note = '',
    DateTime? date,
    String? id,
  }) async {
    saved.add(MoneyTransaction.minorUnits(
      id: id ?? 'paste-test-id',
      title: title,
      categoryId: categoryId ?? (type == TxType.income ? 'income' : 'other'),
      amountMinorUnits: amountMinorUnits,
      type: type,
      date: date ?? DateTime.now(),
      note: note,
    ));
    return true;
  }
}

Widget host(FakeTransactions transactions) => ProviderScope(
      overrides: [
        categoryListNotifierProvider.overrideWith(FakeCategories.new),
        quickAddSuggestedCategoriesProvider
            .overrideWith((ref) async => categories),
        quickAddPreviewProvider.overrideWith((ref, amount) async => null),
        transactionListNotifierProvider.overrideWith(() => transactions),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => QuickAddSheet.show(context),
                child: const Text('Open quick add'),
              ),
            ),
          ),
        ),
      ),
    );

Future<void> openPaste(WidgetTester tester) async {
  await tester.tap(find.text('Open quick add'));
  await tester.pumpAndSettle();
  await tester
      .ensureVisible(find.byKey(const ValueKey('quick-add-paste-message')));
  await tester.tap(find.byKey(const ValueKey('quick-add-paste-message')));
  await tester.pumpAndSettle();
}

Future<void> parseText(WidgetTester tester, String value) async {
  await tester.enterText(
      find.byKey(const ValueKey('paste-message-input')), value);
  await tester.pump();
  await tester.ensureVisible(find.text(AppStrings.pasteParseAction));
  await tester.tap(find.text(AppStrings.pasteParseAction));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'paste success requires confirmation and stores only extracted fields',
      (tester) async {
    final transactions = FakeTransactions();
    await tester.pumpWidget(host(transactions));
    await openPaste(tester);
    const raw = 'Purchase at Metro EGP 125.00 on 06/12/2026';
    await parseText(tester, raw);

    expect(find.byKey(const ValueKey('paste-confirm-amount')), findsOneWidget);
    expect(find.text('Metro'), findsOneWidget);
    expect(transactions.saved, isEmpty);

    await tester
        .ensureVisible(find.byKey(const ValueKey('paste-confirm-save')));
    await tester.tap(find.byKey(const ValueKey('paste-confirm-save')));
    await tester.pumpAndSettle();

    expect(transactions.saved, hasLength(1));
    final saved = transactions.saved.single;
    expect(saved.amountMinorUnits, 12500);
    expect(saved.note, 'Metro');
    expect(saved.title, 'Metro');
    expect(saved.toJson().toString(), isNot(contains(raw)));
  });

  testWidgets('low-confidence message explains why direction needs review',
      (tester) async {
    await tester.pumpWidget(host(FakeTransactions()));
    await openPaste(tester);
    await parseText(tester, 'Card activity at Store EGP 10.00');
    expect(find.textContaining('does not clearly identify'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
              find.byKey(const ValueKey('paste-confirm-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('foreign currency is shown and amount is left empty',
      (tester) async {
    await tester.pumpWidget(host(FakeTransactions()));
    await openPaste(tester);
    await parseText(tester, 'Purchase at Store USD 10.00');
    expect(find.textContaining('uses USD'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('paste-confirm-amount')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('duplicate amount, date, and similar note displays a warning',
      (tester) async {
    final existing = MoneyTransaction.minorUnits(
      id: 'existing',
      title: 'Store',
      categoryId: 'food',
      amountMinorUnits: 1000,
      type: TxType.expense,
      date: DateTime.now(),
      note: 'Store',
    );
    await tester.pumpWidget(host(FakeTransactions([existing])));
    await openPaste(tester);
    await parseText(tester, 'Purchase at Store EGP 10.00');
    expect(find.textContaining('similar expense'), findsOneWidget);
    expect(find.byKey(const ValueKey('paste-confirm-save')), findsOneWidget);
  });

  testWidgets('clipboard denial leaves manual paste field available',
      (tester) async {
    await tester.pumpWidget(host(FakeTransactions()));
    await openPaste(tester);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        throw PlatformException(code: 'clipboard_denied');
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.tap(find.byKey(const ValueKey('paste-from-clipboard')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.pasteClipboardDenied), findsOneWidget);
    expect(find.byKey(const ValueKey('paste-message-input')), findsOneWidget);
  });

  testWidgets('multiple messages are detected without silently saving only one',
      (tester) async {
    await tester.pumpWidget(host(FakeTransactions()));
    await openPaste(tester);
    await parseText(
      tester,
      'Transfer of EGP 35.50 has been instantly debited from your account XXX123 through IPN on 30-11-2026 14:00 with Ref. a1b2c3d4.\n'
      'Transfer of EGP 5005.00 has been instantly debited from your account XXX123 through IPN on 30-11-2026 20:03 with Ref. e5f6a7b8.',
    );
    expect(find.text(AppStrings.pasteMultipleMessagesNotSupported),
        findsOneWidget);
    expect(find.byKey(const ValueKey('paste-confirm-save')), findsNothing);
  });

  testWidgets('nothing parsed offers an empty manual transaction form',
      (tester) async {
    await tester.pumpWidget(host(FakeTransactions()));
    await openPaste(tester);
    await parseText(tester, 'OTP 123456 is your verification code');
    expect(find.text(AppStrings.pasteNothingParsed), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paste-continue-manually')));
    await tester.pumpAndSettle();
    expect(find.byType(AddTransactionDialog), findsOneWidget);
  });
}
