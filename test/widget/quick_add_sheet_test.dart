import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_preview_calculator.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/quick_add_sheet.dart';
import 'package:budget_glass/features/transactions/presentation/providers/quick_add_providers.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

final testCategories = [
  BudgetCategory.minorUnits(
    id: 'food',
    name: 'Food',
    iconCode: Icons.restaurant.codePoint,
    colorValue: 0xFF008577,
    monthlyLimitMinorUnits: 100000,
  ),
  BudgetCategory.minorUnits(
    id: 'transport',
    name: 'Transport',
    iconCode: Icons.directions_bus.codePoint,
    colorValue: 0xFF6750A4,
    monthlyLimitMinorUnits: 50000,
  ),
];

class FakeCategoryNotifier extends CategoryListNotifier {
  @override
  Future<List<BudgetCategory>> build() async => testCategories;
}

class FakeTransactionNotifier extends TransactionListNotifier {
  final List<MoneyTransaction> saved = [];
  Completer<void>? saveGate;
  bool returnFalse = false;
  int addCalls = 0;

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
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_preview_calculator.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/quick_add_sheet.dart';
import 'package:budget_glass/features/transactions/presentation/providers/quick_add_providers.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

final testCategories = [
  BudgetCategory.minorUnits(
    id: 'food',
    name: 'Food',
    iconCode: Icons.restaurant.codePoint,
    colorValue: 0xFF008577,
    monthlyLimitMinorUnits: 100000,
  ),
  BudgetCategory.minorUnits(
    id: 'transport',
    name: 'Transport',
    iconCode: Icons.directions_bus.codePoint,
    colorValue: 0xFF6750A4,
    monthlyLimitMinorUnits: 50000,
  ),
];

class FakeCategoryNotifier extends CategoryListNotifier {
  @override
  Future<List<BudgetCategory>> build() async => testCategories;
}

class FakeTransactionNotifier extends TransactionListNotifier {
  final List<MoneyTransaction> saved = [];
  Completer<void>? saveGate;
  bool returnFalse = false;
  int addCalls = 0;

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
      id: id ?? 'test-id',
      title: title,
      categoryId: categoryId ?? 'other',
      amountMinorUnits: amountMinorUnits,
      type: type,
      date: date ?? DateTime(2026, 12, 6),
      note: note,
    ));
    return true;
  }

  @override
  Future<bool> deleteTransaction(String id) async {
    saved.removeWhere((transaction) => transaction.id == id);
    return true;
  }
}

Widget testHost(
  FakeTransactionNotifier notifier, {
  QuickAddPreview? preview,
  bool hidePreview = false,
}) {
  return ProviderScope(
    overrides: [
      categoryListNotifierProvider.overrideWith(FakeCategoryNotifier.new),
      quickAddSuggestedCategoriesProvider
          .overrideWith((ref) async => testCategories),
      quickAddPreviewProvider.overrideWith(
        (ref, amount) async => hidePreview
            ? null
            : preview ??
                QuickAddPreview(
                  leftMinorUnits: amount < 10000 ? 7500 : 0,
                  overByMinorUnits: amount < 10000 ? 0 : amount - 7500,
                ),
      ),
      transactionListNotifierProvider.overrideWith(() => notifier),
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
}

void main() {
  testWidgets('amount followed by one category tap saves and offers undo',
      (tester) async {
    final notifier = FakeTransactionNotifier();
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '125.50');
    await tester.tap(find.byKey(const ValueKey('quick-add-category-food')));
    await tester.pumpAndSettle();

    expect(notifier.saved, hasLength(1));
    expect(notifier.saved.single.amountMinorUnits, 12550);
    expect(notifier.saved.single.categoryId, 'food');
    expect(find.text(AppStrings.quickAddUndo), findsOneWidget);

    await tester.tap(find.text(AppStrings.quickAddUndo));
    await tester.pumpAndSettle();
    expect(notifier.saved, isEmpty);
  });


  testWidgets('rapid category callback invocations save once and create one undo',
      (tester) async {
    final notifier = FakeTransactionNotifier()
      ..saveGate = Completer<void>();
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '125.50');

    final chip = find.byKey(const ValueKey('quick-add-category-food'));
    final callback = tester.widget<ActionChip>(chip).onPressed!;
    callback();
    callback();
    await tester.pump();

    expect(notifier.addCalls, 1);
    expect(
      tester.widget<TextField>(
        find.byKey(const ValueKey('quick-add-amount')),
      ).enabled,
      isFalse,
    );
    expect(tester.widget<ActionChip>(chip).onPressed, isNull);

    notifier.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(notifier.saved, hasLength(1));
    expect(notifier.addCalls, 1);
    expect(find.text(AppStrings.quickAddUndo), findsOneWidget);
  });

  testWidgets('failed category save re-enables the amount field and chips',
      (tester) async {
    final notifier = FakeTransactionNotifier()..returnFalse = true;
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '125.50');
    await tester.tap(find.byKey(const ValueKey('quick-add-category-food')));
    await tester.pumpAndSettle();

    expect(notifier.addCalls, 1);
    expect(notifier.saved, isEmpty);
    expect(find.text(AppStrings.quickAddSaveFailed), findsOneWidget);
    expect(
      tester.widget<TextField>(
        find.byKey(const ValueKey('quick-add-amount')),
      ).enabled,
      isTrue,
    );
    expect(
      tester
          .widget<ActionChip>(
              find.byKey(const ValueKey('quick-add-category-food')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('invalid amount shows inline error and retains typed value',
      (tester) async {
    final notifier = FakeTransactionNotifier();
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '1.239');
    await tester.tap(find.byKey(const ValueKey('quick-add-category-food')));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.quickAddInvalidAmount), findsOneWidget);
    expect(
      (tester.widget<TextField>(
        find.byKey(const ValueKey('quick-add-amount')),
      )).controller!.text,
      '1.239',
    );
    expect(notifier.saved, isEmpty);
  });

  testWidgets('shows left-today and over-allowance preview states',
      (tester) async {
    final notifier = FakeTransactionNotifier();
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '10');
    await tester.pumpAndSettle();
    expect(
      find.text(AppStrings.quickAddLeftToday('EGP 75')),
      findsOneWidget,
    );

    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '100');
    await tester.pumpAndSettle();
    expect(
      find.text(AppStrings.quickAddOverAllowance('EGP 25')),
      findsOneWidget,
    );
  });

  testWidgets('hides preview when the provider reports no configured budget',
      (tester) async {
    final notifier = FakeTransactionNotifier();
    await tester.pumpWidget(testHost(notifier, hidePreview: true));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('quick-add-amount')), '10');
    await tester.pumpAndSettle();
    expect(find.textContaining('left today after this'), findsNothing);
  });

  testWidgets('sheet remains scrollable with keyboard open at phone width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final notifier = FakeTransactionNotifier();
    await tester.pumpWidget(testHost(notifier));
    await tester.tap(find.text('Open quick add'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(AppStrings.quickAddMore));
    await tester.tap(find.text(AppStrings.quickAddMore));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('quick-add-amount')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-add-note')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
