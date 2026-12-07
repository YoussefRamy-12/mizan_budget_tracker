@Tags(['ui-snapshot'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/app/home_shell.dart';
import 'package:budget_glass/core/theme/app_theme.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/about/presentation/pages/about_screen.dart';
import 'package:budget_glass/features/backup/presentation/dialogs/backup_dialog.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/safe_to_spend_providers.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/onboarding/presentation/pages/quick_setup_page.dart';
import 'package:budget_glass/features/onboarding/presentation/providers/quick_setup_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/add_transaction_dialog.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/quick_add_sheet.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/domain/services/goal_calculator.dart';
import 'package:budget_glass/features/goals/presentation/pages/goal_detail_page.dart';
import 'package:budget_glass/features/goals/presentation/pages/goal_form_page.dart';
import 'package:budget_glass/features/goals/presentation/pages/goals_page.dart';
import 'package:budget_glass/features/goals/presentation/providers/goal_providers.dart';
import 'package:budget_glass/features/goals/presentation/sheets/goal_contribution_sheet.dart';

final snapshotDate = DateTime(2026, 3, 15, 10);

const categories = <BudgetCategory>[
  BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 0xe25a,
      colorValue: 0xFFEF8B55,
      monthlyLimitMinorUnits: 500000),
  BudgetCategory.minorUnits(
      id: 'transport',
      name: 'Transport',
      iconCode: 0xe1d7,
      colorValue: 0xFF55A99C,
      monthlyLimitMinorUnits: 150000),
  BudgetCategory.minorUnits(
      id: 'shopping',
      name: 'Shopping',
      iconCode: 0xe59c,
      colorValue: 0xFF6C9EEB,
      monthlyLimitMinorUnits: 200000),
];
final transactions = <MoneyTransaction>[
  MoneyTransaction.minorUnits(
      id: 'tx-1',
      title: 'Weekly groceries',
      categoryId: 'food',
      amountMinorUnits: 125000,
      type: TxType.expense,
      date: DateTime(2026, 3, 1),
      note: 'Market'),
  MoneyTransaction.minorUnits(
      id: 'tx-2',
      title: 'Monthly salary',
      categoryId: 'income',
      amountMinorUnits: 2500000,
      type: TxType.income,
      date: DateTime(2026, 3, 1)),
  MoneyTransaction.minorUnits(
      id: 'tx-3',
      title: 'Metro card',
      categoryId: 'transport',
      amountMinorUnits: 35000,
      type: TxType.expense,
      date: DateTime(2026, 3, 2)),
];

const bucketCategories = <BudgetCategory>[
  BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food · on track',
      iconCode: 0xe25a,
      colorValue: 0xFFEF8B55,
      monthlyLimitMinorUnits: 500000),
  BudgetCategory.minorUnits(
      id: 'transport',
      name: 'Transport · watch',
      iconCode: 0xe1d7,
      colorValue: 0xFF55A99C,
      monthlyLimitMinorUnits: 150000),
  BudgetCategory.minorUnits(
      id: 'utilities',
      name: 'Utilities · over pace',
      iconCode: 0xe0b0,
      colorValue: 0xFF8E7FFF,
      monthlyLimitMinorUnits: 400000),
  BudgetCategory.minorUnits(
      id: 'shopping',
      name: 'Shopping · exceeded',
      iconCode: 0xe59c,
      colorValue: 0xFF6C9EEB,
      monthlyLimitMinorUnits: 200000),
  BudgetCategory.minorUnits(
      id: 'entertainment',
      name: 'Entertainment',
      iconCode: 0xe40f,
      colorValue: 0xFFB58AD9,
      monthlyLimitMinorUnits: 200000),
  BudgetCategory.minorUnits(
      id: 'flex-zero',
      name: 'Zero flexible limit',
      iconCode: 0xe8b2,
      colorValue: 0xFF9AA0A6,
      monthlyLimitMinorUnits: 0),
  BudgetCategory.minorUnits(
      id: 'savings',
      name: 'Savings goal',
      iconCode: 0xe8e5,
      colorValue: 0xFF45C7A5,
      monthlyLimitMinorUnits: 500000),
];

const bucketPlan = <String, dynamic>{
  'name': 'Needs / Wants / Savings',
  'buckets': [
    {
      'id': 'needs',
      'name': 'Needs',
      'type': 'spending',
      'percentage': 50,
      'categoryIds': ['food', 'transport', 'utilities', 'flex-zero']
    },
    {
      'id': 'wants',
      'name': 'Wants',
      'type': 'spending',
      'percentage': 30,
      'categoryIds': ['shopping', 'entertainment']
    },
    {
      'id': 'savings',
      'name': 'Savings',
      'type': 'saving',
      'percentage': 20,
      'categoryIds': ['savings']
    },
  ],
};

final bucketTransactions = <MoneyTransaction>[
  MoneyTransaction.minorUnits(
      id: 'bucket-food',
      title: 'Groceries',
      categoryId: 'food',
      amountMinorUnits: 100000,
      type: TxType.expense,
      date: DateTime(2026, 3, 5)),
  MoneyTransaction.minorUnits(
      id: 'bucket-transport',
      title: 'Transport pass',
      categoryId: 'transport',
      amountMinorUnits: 90000,
      type: TxType.expense,
      date: DateTime(2026, 3, 8)),
  MoneyTransaction.minorUnits(
      id: 'bucket-utilities',
      title: 'Electricity',
      categoryId: 'utilities',
      amountMinorUnits: 320000,
      type: TxType.expense,
      date: DateTime(2026, 3, 12)),
  MoneyTransaction.minorUnits(
      id: 'bucket-shopping',
      title: 'Shopping',
      categoryId: 'shopping',
      amountMinorUnits: 240000,
      type: TxType.expense,
      date: DateTime(2026, 3, 10)),
  MoneyTransaction.minorUnits(
      id: 'bucket-entertainment',
      title: 'Cinema',
      categoryId: 'entertainment',
      amountMinorUnits: 10000,
      type: TxType.expense,
      date: DateTime(2026, 3, 11)),
  MoneyTransaction.minorUnits(
      id: 'bucket-savings',
      title: 'Savings contribution',
      categoryId: 'savings',
      amountMinorUnits: 75000,
      type: TxType.expense,
      date: DateTime(2026, 3, 13)),
  MoneyTransaction.minorUnits(
      id: 'bucket-income',
      title: 'Monthly salary',
      categoryId: 'income',
      amountMinorUnits: 2500000,
      type: TxType.income,
      date: DateTime(2026, 3, 1)),
];

final bucketRecurringRules = <RecurringRule>[
  RecurringRule(
    id: 'recurring-internet',
    type: TxType.expense,
    amountMinorUnits: 25000,
    categoryId: 'utilities',
    title: 'Internet bill',
    frequency: RecurrenceFrequency.weekly,
    startDate: DateTime(2026, 3, 1),
    lastPostedDate: DateTime(2026, 3, 8),
  ),
];

class FakeCategories extends CategoryListNotifier {
  FakeCategories(this.rows);
  final List<BudgetCategory> rows;
  @override
  Future<List<BudgetCategory>> build() async => rows;
}

class FakeTransactions extends TransactionListNotifier {
  FakeTransactions(this.rows);
  final List<MoneyTransaction> rows;
  @override
  Future<List<MoneyTransaction>> build() async => rows;
}

class Viewport {
  const Viewport(this.name, this.size, this.dark, {this.scale = 1});
  final String name;
  final Size size;
  final bool dark;
  final double scale;
}

const viewports = <Viewport>[
  Viewport('phone_dark', Size(375, 812), true),
  Viewport('phone_light', Size(375, 812), false),
  Viewport('phone_200_text_dark', Size(375, 812), true, scale: 2),
  Viewport('tablet_dark', Size(820, 1180), true),
  Viewport('desktop_dark', Size(1280, 800), true),
];
late Viewport activeViewport;
late SharedPreferences prefs;

const snapshotFontFamily = 'IBM Plex Sans';
var snapshotFontLoaded = false;

Future<void> loadSnapshotFont() async {
  if (snapshotFontLoaded) return;
  final fontFile = File('test/ui_snapshots/fonts/IBMPlexSans-Regular.ttf');
  if (!fontFile.existsSync()) {
    throw StateError(
        'Snapshot font is missing. Run scripts/ensure_snapshot_font.ps1 first.');
  }
  final bytes = fontFile.readAsBytesSync();
  final loader = FontLoader(snapshotFontFamily)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  snapshotFontLoaded = true;
}

ThemeData snapshotTheme(Viewport viewport) {
  final theme = AppTheme.buildTheme(
    viewport.dark ? Brightness.dark : Brightness.light,
  );
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: snapshotFontFamily),
    primaryTextTheme:
        theme.primaryTextTheme.apply(fontFamily: snapshotFontFamily),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final scenarios = <String, Future<void> Function(WidgetTester)>{
    for (var step = 0; step < 7; step++)
      'setup_step_${step + 1}': (t) => pumpSetup(t, step),
    'goals_empty': (t) => pumpGoalScenario(t, 'empty'),
    'goals_all_statuses': (t) => pumpGoalScenario(t, 'list'),
    'goal_detail': (t) => pumpGoalScenario(t, 'detail'),
    'goal_contribution_sheet': (t) => pumpGoalScenario(t, 'contribution'),
    'goal_create_validation_error': (t) => pumpGoalScenario(t, 'form_error'),
    'dashboard_empty': (t) => pumpShell(t, true, 0),
    'dashboard_populated': (t) => pumpShell(t, false, 0),
    'dashboard_buckets': (t) => pumpBucketShell(t, 0),
    'add_transaction_sheet': pumpAdd,
    'quick_add_expense_sheet': pumpQuickAdd,
    'paste_review_single_expense': (t) =>
        pumpPasteReview(t, 'Purchase at Metro EGP 125.00'),
    'paste_review_multi_message': (t) =>
        pumpPasteReview(t, snapshotTwoIpnMessages),
    'paste_review_foreign_currency_warning': (t) =>
        pumpPasteReview(t, 'Purchase at Store USD 10.00'),
    'paste_memory_confident': (t) => pumpMerchantMemoryPasteReview(
          t,
          'Purchase at Metro EGP 125.00',
          history: [
            for (var i = 0; i < 3; i++)
              MoneyTransaction.minorUnits(
                id: 'memory-metro-$i',
                title: 'Metro',
                categoryId: 'food',
                amountMinorUnits: 12500,
                type: TxType.expense,
                date: DateTime(2026, 3, 1 + i),
                note: 'Metro',
              ),
          ],
        ),
    'paste_memory_tentative': (t) => pumpMerchantMemoryPasteReview(
          t,
          'Purchase at Corner Cafe EGP 125.00',
          history: [
            MoneyTransaction.minorUnits(
              id: 'memory-cafe',
              title: 'Corner Cafe',
              categoryId: 'food',
              amountMinorUnits: 12500,
              type: TxType.expense,
              date: DateTime(2026, 3, 1),
              note: 'Corner Cafe',
            ),
          ],
        ),
    'paste_memory_no_suggestion': (t) => pumpMerchantMemoryPasteReview(
          t,
          'Purchase at Unknown Shop EGP 125.00',
          history: transactions,
        ),
    'transactions_empty': (t) => pumpShell(t, true, 1),
    'transactions_populated': (t) => pumpShell(t, false, 1),
    'budgets': (t) => pumpShell(t, false, 2),
    'budgets_buckets': (t) => pumpBucketShell(t, 2),
    'analytics_empty': (t) => pumpShell(t, true, 4),
    'analytics_populated': (t) => pumpShell(t, false, 4),
    'backup': pumpBackup,
    'about': pumpAbout,
    'profile_menu': pumpMenu,
  };
  for (final scenario in scenarios.entries) {
    for (final viewport in viewports) {
      testWidgets('${scenario.key}__${viewport.name}', (tester) async {
        activeViewport = viewport;
        await configure(tester, viewport);
        final semanticsHandle = tester.ensureSemantics();
        final errors = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await scenario.value(tester);
          await tester.pumpAndSettle(const Duration(milliseconds: 100));
          final pendingException = tester.takeException();
          if (pendingException != null) {
            errors.add(FlutterErrorDetails(exception: pendingException));
          }
          final report = buildReport(tester, viewport, scenario.key, errors);
          Directory('docs/ui_snapshots').createSync(recursive: true);
          File('docs/ui_snapshots/${scenario.key}__${viewport.name}.txt')
              .writeAsStringSync(report);
          writeSummary();
          await expectLater(
              find.byKey(const ValueKey('snapshot-capture')),
              matchesGoldenFile(
                  '../../docs/ui_snapshots/png/${scenario.key}__${viewport.name}.png'));
        } finally {
          semanticsHandle.dispose();
          FlutterError.onError = previous;
        }
      });
    }
  }
}

Future<void> configure(WidgetTester t, Viewport v) async {
  await loadSnapshotFont();
  final pixelRatio = 375 / v.size.width;
  t.view.devicePixelRatio = pixelRatio;
  t.view.physicalSize =
      Size(v.size.width * pixelRatio, v.size.height * pixelRatio);
  t.platformDispatcher.textScaleFactorTestValue = v.scale;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  prefs = await SharedPreferences.getInstance();
}

Widget capture(Widget child, Viewport v, {bool keyboardOpen = false}) =>
    RepaintBoundary(
        key: const ValueKey('snapshot-capture'),
        child: MediaQuery(
            data: MediaQueryData(
                size: v.size,
                textScaler: TextScaler.linear(v.scale),
                viewInsets: keyboardOpen
                    ? const EdgeInsets.only(bottom: 280)
                    : EdgeInsets.zero),
            child: Theme(data: snapshotTheme(v), child: child)));
ProviderScope scope({
  required bool empty,
  required Widget child,
  bool bucketed = false,
  List<BudgetCategory>? categoriesOverride,
  List<MoneyTransaction>? transactionsOverride,
}) {
  final fixtureCategories = empty
      ? const <BudgetCategory>[]
      : categoriesOverride ?? (bucketed ? bucketCategories : categories);
  final fixtureTransactions = empty
      ? const <MoneyTransaction>[]
      : transactionsOverride ?? (bucketed ? bucketTransactions : transactions);
  return ProviderScope(overrides: [
    sharedPreferencesProvider.overrideWith((ref) => prefs),
    safeToSpendClockProvider.overrideWith((ref) => () => snapshotDate),
    categoryListNotifierProvider
        .overrideWith(() => FakeCategories(fixtureCategories)),
    transactionListNotifierProvider
        .overrideWith(() => FakeTransactions(fixtureTransactions)),
    quickSetupStateProvider.overrideWith((ref) => Future.value(
          BudgetStoredState(
            categories: fixtureCategories,
            transactions: fixtureTransactions,
            recurringRules: bucketed ? bucketRecurringRules : const [],
            settings: {
              'setupCompleted': true,
              'setupStep': 'finish',
              'monthlyIncomeMinor': 2500000,
              'currency': 'EGP',
              'plan': bucketed ? bucketPlan : null,
              'draft': null,
            },
          ),
        )),
  ], child: child);
}

Future<void> pumpSetup(WidgetTester t, int step) async {
  final setupSettings = <String, dynamic>{
    'draft': {
      'step': step,
      'planName': '50 / 30 / 20',
      'income': '25000',
      'buckets': [
        {
          'id': 'needs',
          'name': 'Needs',
          'percentage': 50,
          'type': 'spending',
          'categories': [
            {'name': 'Food', 'amountMinor': 1250000}
          ]
        },
        {
          'id': 'wants',
          'name': 'Wants',
          'percentage': 30,
          'type': 'spending',
          'categories': [
            {'name': 'Shopping', 'amountMinor': 750000}
          ]
        },
        {
          'id': 'savings',
          'name': 'Savings',
          'percentage': 20,
          'type': 'saving',
          'categories': [
            {'name': 'Savings', 'amountMinor': 500000}
          ]
        },
      ]
    }
  };
  await t.pumpWidget(capture(
    ProviderScope(
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: QuickSetupPage(settings: setupSettings),
      ),
    ),
    activeViewport,
  ));
}

Future<void> pumpBucketShell(WidgetTester t, int tab) async {
  await SharedPreferencesBudgetDataSource(prefs).saveState(
    BudgetStoredState(
      categories: bucketCategories,
      transactions: bucketTransactions,
      recurringRules: bucketRecurringRules,
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 2500000,
        'currency': 'EGP',
        'plan': bucketPlan,
        'draft': null,
      },
    ),
  );
  await t.pumpWidget(capture(
    scope(
      empty: false,
      bucketed: true,
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: const HomeShell(),
      ),
    ),
    activeViewport,
  ));
  await t.pumpAndSettle();
  if (tab > 0) {
    final labels = activeViewport.size.width >= 900
        ? ['Overview', 'Transactions', 'Budgets', 'Goals', 'Budget Analysis']
        : ['Home', 'Activity', 'Budgets', 'Goals', 'Analysis'];
    final f = find.text(labels[tab]);
    if (f.evaluate().isNotEmpty) await t.tap(f.last);
    await t.pumpAndSettle();
  }
}

Future<void> pumpShell(WidgetTester t, bool empty, int tab) async {
  await t.pumpWidget(capture(
      scope(
          empty: empty,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport), home: const HomeShell())),
      activeViewport));
  await t.pumpAndSettle();
  if (tab > 0) {
    final labels = activeViewport.size.width >= 900
        ? ['Overview', 'Transactions', 'Budgets', 'Goals', 'Analysis']
        : ['Home', 'Activity', 'Budgets', 'Goals', 'Analysis'];
    final f = find.text(labels[tab]);
    if (f.evaluate().isNotEmpty) await t.tap(f.last);
    await t.pumpAndSettle();
  }
}

Future<void> pumpAdd(WidgetTester t) async {
  await t.pumpWidget(capture(
      scope(
          empty: false,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport),
              home: Builder(
                  builder: (c) => Scaffold(
                      body: FilledButton(
                          onPressed: () => AddTransactionDialog.show(c),
                          child: const Text('Open add transaction')))))),
      activeViewport));
  await t.tap(find.text('Open add transaction'));
  await t.pumpAndSettle();
}

Future<void> pumpQuickAdd(WidgetTester t) async {
  await SharedPreferencesBudgetDataSource(prefs).saveState(
    BudgetStoredState(
      categories: bucketCategories,
      transactions: bucketTransactions,
      recurringRules: bucketRecurringRules,
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 2500000,
        'currency': 'EGP',
        'plan': bucketPlan,
        'draft': null,
      },
    ),
  );
  await t.pumpWidget(capture(
    scope(
      empty: false,
      bucketed: true,
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => QuickAddSheet.show(context),
              child: const Text('Open quick add'),
            ),
          ),
        ),
      ),
    ),
    activeViewport,
  ));
  await t.tap(find.text('Open quick add'));
  await t.pumpAndSettle();
}

const snapshotTwoIpnMessages =
    'Transfer of EGP 35.50 has been instantly debited from your account XXX123 through IPN on 30-11-2026 14:00 with Ref. a1b2c3d4.\n'
    'Transfer of EGP 5005.00 has been instantly debited from your account XXX123 through IPN on 30-11-2026 20:03 with Ref. e5f6a7b8.';

Future<void> pumpPasteReview(WidgetTester t, String message) async {
  await pumpQuickAdd(t);
  final pasteAction = find.byKey(const ValueKey('quick-add-paste-message'));
  await t.ensureVisible(pasteAction);
  await t.tap(pasteAction);
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const ValueKey('paste-message-input')), message);
  await t.pump();
  final parseAction = find.text(AppStrings.pasteParseAction);
  await t.ensureVisible(parseAction);
  await t.tap(parseAction);
  await t.pumpAndSettle();
}

Future<void> pumpMerchantMemoryPasteReview(
  WidgetTester t,
  String message, {
  required List<MoneyTransaction> history,
}) async {
  await SharedPreferencesBudgetDataSource(prefs).saveState(
    BudgetStoredState(
      categories: categories,
      transactions: history,
      recurringRules: const [],
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 2500000,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
      },
    ),
  );
  await t.pumpWidget(capture(
    scope(
      empty: false,
      categoriesOverride: categories,
      transactionsOverride: history,
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => QuickAddSheet.show(context),
              child: const Text('Open quick add'),
            ),
          ),
        ),
      ),
    ),
    activeViewport,
  ));
  await t.tap(find.text('Open quick add'));
  await t.pumpAndSettle();
  final pasteAction = find.byKey(const ValueKey('quick-add-paste-message'));
  await t.ensureVisible(pasteAction);
  await t.tap(pasteAction);
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const ValueKey('paste-message-input')), message);
  await t.pump();
  final parseAction = find.text(AppStrings.pasteParseAction);
  await t.ensureVisible(parseAction);
  await t.tap(parseAction);
  await t.pumpAndSettle();
}

Future<void> pumpGoalScenario(WidgetTester t, String scenario) async {
  final goals = <Goal>[
    Goal(
      id: 'goal-on-track',
      name: 'Emergency fund',
      targetPiastres: 1000000,
      targetDate: DateTime(2026, 4, 15),
      categoryId: 'savings',
      createdAt: DateTime(2026, 3, 1),
    ),
    Goal(
      id: 'goal-behind',
      name: 'New laptop',
      targetPiastres: 800000,
      targetDate: DateTime(2026, 4, 15),
      categoryId: 'savings',
      createdAt: DateTime(2026, 3, 1),
    ),
    Goal(
      id: 'goal-overdue',
      name: 'Car repair',
      targetPiastres: 500000,
      targetDate: DateTime(2026, 3, 14),
      categoryId: 'savings',
      createdAt: DateTime(2026, 3, 1),
    ),
    Goal(
      id: 'goal-completed',
      name: 'Weekend trip',
      targetPiastres: 200000,
      targetDate: DateTime(2026, 4, 15),
      categoryId: 'savings',
      createdAt: DateTime(2026, 3, 1),
    ),
  ];
  final linkedTransactions = <MoneyTransaction>[
    MoneyTransaction.minorUnits(
      id: 'goal-on-track-tx',
      title: 'Emergency fund',
      categoryId: 'savings',
      amountMinorUnits: 500000,
      type: TxType.expense,
      date: DateTime(2026, 3, 12),
      note: 'Monthly transfer',
      goalId: 'goal-on-track',
    ),
    MoneyTransaction.minorUnits(
      id: 'goal-completed-tx',
      title: 'Weekend trip',
      categoryId: 'savings',
      amountMinorUnits: 200000,
      type: TxType.expense,
      date: DateTime(2026, 3, 10),
      note: 'Trip savings',
      goalId: 'goal-completed',
    ),
  ];
  final progress = goals
      .map((goal) => GoalCalculator.calculate(
            goal: goal,
            transactions: linkedTransactions,
            now: snapshotDate,
            resolvedCategoryId: 'savings',
          ))
      .toList();
  final selected = progress.first;
  final child = switch (scenario) {
    'empty' => const Scaffold(
        body: SingleChildScrollView(child: GoalsPage()),
      ),
    'list' => const Scaffold(
        body: SingleChildScrollView(child: GoalsPage()),
      ),
    'detail' => const GoalDetailPage(goalId: 'goal-on-track'),
    'form_error' => const GoalFormPage(),
    _ => Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => GoalContributionSheet.show(context, selected),
              child: const Text('Open goal contribution'),
            ),
          ),
        ),
      ),
  };
  await t.pumpWidget(capture(
    ProviderScope(
      overrides: [
        goalClockProvider.overrideWith((ref) => () => snapshotDate),
        allGoalProgressProvider.overrideWith((ref) async =>
            scenario == 'empty' ? const <GoalProgress>[] : progress),
        savingGoalCategoriesProvider.overrideWith(
          (ref) async => [bucketCategories.last],
        ),
        transactionListNotifierProvider.overrideWith(
          () => FakeTransactions(linkedTransactions),
        ),
      ],
      child: MaterialApp(theme: snapshotTheme(activeViewport), home: child),
    ),
    activeViewport,
    keyboardOpen: scenario == 'contribution' || scenario == 'form_error',
  ));
  await t.pumpAndSettle();
  if (scenario == 'contribution') {
    await t.tap(find.text('Open goal contribution'));
    await t.pumpAndSettle();
  } else if (scenario == 'form_error') {
    await t.tap(find.text('Save goal'));
    await t.pumpAndSettle();
  }
}

Future<void> pumpBackup(WidgetTester t) async {
  await t.pumpWidget(capture(
      scope(
          empty: false,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport),
              home: Builder(
                  builder: (c) => Scaffold(
                      body: FilledButton(
                          onPressed: () => BackupDialog.show(c),
                          child: const Text('Open backup')))))),
      activeViewport));
  await t.tap(find.text('Open backup'));
  await t.pumpAndSettle();
}

Future<void> pumpAbout(WidgetTester t) async {
  await t.pumpWidget(capture(
      MaterialApp(
          theme: snapshotTheme(activeViewport),
          home: Builder(
              builder: (c) => Scaffold(
                  body: FilledButton(
                      onPressed: () => AboutScreen.show(c),
                      child: const Text('Open about'))))),
      activeViewport));
  await t.tap(find.text('Open about'));
  await t.pumpAndSettle();
}

Future<void> pumpMenu(WidgetTester t) async {
  await t.pumpWidget(capture(
    MaterialApp(
      theme: snapshotTheme(activeViewport),
      home: Scaffold(
        body: Center(
          child: PopupMenuButton<String>(
            tooltip: 'Appearance and information',
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'system', child: Text('System theme')),
              PopupMenuItem(value: 'light', child: Text('Light theme')),
              PopupMenuItem(value: 'dark', child: Text('Dark theme')),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'budget_plan',
                child: Text('Manage budget plan'),
              ),
              PopupMenuItem(
                value: 'export_plan',
                child: Text('Export budget plan'),
              ),
              PopupMenuItem(value: 'about', child: Text('About Mizan')),
            ],
          ),
        ),
      ),
    ),
    activeViewport,
  ));
  await t.tap(find.byTooltip('Appearance and information'));
  await t.pumpAndSettle();
}

String buildReport(WidgetTester t, Viewport v, String scenario,
    List<FlutterErrorDetails> errors) {
  final b = StringBuffer()
    ..writeln('MIZAN UI SNAPSHOT AUDIT')
    ..writeln('Scenario: $scenario')
    ..writeln('Configuration: ${v.name}')
    ..writeln(
        'Viewport: ${v.size.width.toInt()} × ${v.size.height.toInt()} logical px')
    ..writeln('Brightness: ${v.dark ? 'dark' : 'light'}')
    ..writeln('Text scale: ${v.scale}\n')
    ..writeln('VISIBLE TEXT (widget traversal order)');
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    final s = w.data ?? w.textSpan?.toPlainText();
    if (s != null && s.trim().isNotEmpty) b.writeln('- $s');
  }
  b.writeln('\nSEMANTICS TREE (label / role / actions)');
  final root = t.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    b.writeln('[No semantics tree produced]');
  } else {
    void walk(SemanticsNode n, int d) {
      final x = n.getSemanticsData();
      final role = x.hasFlag(SemanticsFlag.isButton)
          ? 'button'
          : x.hasFlag(SemanticsFlag.isTextField)
              ? 'text field'
              : x.hasFlag(SemanticsFlag.isHeader)
                  ? 'header'
                  : x.hasFlag(SemanticsFlag.isLink)
                      ? 'link'
                      : 'node';
      final isInteractive = x.hasAction(SemanticsAction.tap) ||
          x.hasAction(SemanticsAction.longPress);
      final isSmallTarget =
          isInteractive && (n.rect.width < 48 || n.rect.height < 48);
      b.writeln(
        '${'  ' * d}- ${x.label.isEmpty ? '(no label)' : x.label} | $role | ${x.hasAction(SemanticsAction.tap) ? 'tap ' : ''}${x.hasAction(SemanticsAction.longPress) ? 'longPress' : ''} | ${n.rect.width.toStringAsFixed(1)}×${n.rect.height.toStringAsFixed(1)}${isSmallTarget ? ' [FLAG: interactive semantics target below 48×48]' : ''}',
      );
      n.visitChildren((c) {
        walk(c, d + 1);
        return true;
      });
    }

    walk(root, 0);
  }
  b.writeln(
      '\nDECORATIVE ELEMENTS (not independent controls; excluded from tap-target scoring)');
  for (final e in find.byType(Icon).evaluate()) {
    final render = e.findRenderObject();
    if (render is RenderBox &&
        render.hasSize &&
        (render.size.width < 48 || render.size.height < 48)) {
      final icon = e.widget as Icon;
      b.writeln(
        '- Icon glyph codePoint=${icon.icon?.codePoint ?? 'unknown'}: ${render.size.width.toStringAsFixed(1)}×${render.size.height.toStringAsFixed(1)} (decorative glyph; actionable parent, if any, is measured in the semantics tree)',
      );
    }
  }
  b.writeln(
      'Only semantics nodes with tap/long-press actions are treated as real controls.');
  final theme = Theme.of(t.element(find.byType(Scaffold).first));
  final c = theme.colorScheme;
  b.writeln('\nKEY COLORS AND CONTRAST');
  contrast(b, 'onSurface / surface', c.onSurface, c.surface);
  contrast(b, 'onSurfaceVariant / surface', c.onSurfaceVariant, c.surface);
  contrast(b, 'onPrimary / primary', c.onPrimary, c.primary);
  contrast(b, 'onSecondary / secondary', c.onSecondary, c.secondary);
  b.writeln(
      'Text widget foregrounds against their nearest Material background:');
  final textThresholds = <String, double>{};
  final textColors = <String, Color>{};
  final textBackgrounds = <String, Color>{};
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final foreground = style.color ?? c.onSurface;
    var background = c.surface;
    element.visitAncestorElements((ancestor) {
      final ancestorWidget = ancestor.widget;
      if (ancestorWidget is Material &&
          ancestorWidget.color != null &&
          ancestorWidget.color!.alpha > 0) {
        background = Color.alphaBlend(ancestorWidget.color!, c.surface);
        return false;
      }
      return true;
    });
    final fontSize = style.fontSize ?? 14;
    final isLarge = fontSize >= 24 ||
        (fontSize >= 18.66 &&
            (style.fontWeight ?? FontWeight.normal).index >=
                FontWeight.w700.index);
    final threshold = isLarge ? 3.0 : 4.5;
    final key = '${hex(foreground)}/${hex(background)}';
    textThresholds[key] = math.max(textThresholds[key] ?? 0, threshold);
    textColors[key] = foreground;
    textBackgrounds[key] = background;
  }
  for (final key in textThresholds.keys) {
    final foreground = textColors[key]!;
    final background = textBackgrounds[key]!;
    final ratio = contrastRatio(foreground, background);
    final threshold = textThresholds[key]!;
    b.writeln(
      '- fg=${hex(foreground)} bg=${hex(background)} ratio=${ratio.toStringAsFixed(2)}:1 threshold=${threshold.toStringAsFixed(1)}:1${ratio < threshold ? ' [FLAG: below WCAG AA]' : ''}',
    );
  }
  b.writeln('\nLAYOUT OVERFLOW / CLIPPING EXCEPTIONS');
  if (errors.isEmpty) {
    b.writeln('None captured during pump.');
  } else {
    for (final e in errors) {
      b.writeln('[FLAG] ${e.exception}');
      if (e.context != null) {
        b.writeln('  Context: ${e.context!.toDescription()}');
      }
    }
  }
  if (scenario.startsWith('dashboard_') && v.size.width == 375) {
    b.writeln(
        '\nDASHBOARD HEADER FIT DIAGNOSTIC (375 logical px; no layout changes)');
    final previousMonth = find.byTooltip('Previous month');
    final headerRows = find.ancestor(
      of: previousMonth,
      matching: find.byType(Row),
    );
    if (headerRows.evaluate().isNotEmpty) {
      final headerRow = headerRows.first;
      final rowRect = t.getRect(headerRow);
      b.writeln(
          '- Header Row: ${rowRect.width.toStringAsFixed(1)}×${rowRect.height.toStringAsFixed(1)}; right edge=${rowRect.right.toStringAsFixed(1)}');
      final monthLabel = find.text(DateFormat('MMM yyyy').format(snapshotDate));
      final widgets = <String, Finder>{
        'brand title Text (mizan)': find.text('mizan'),
        'previous month IconButton': previousMonth,
        'month selector Text': monthLabel,
        'next month IconButton': find.byTooltip('Next month'),
        'backup IconButton': find.byTooltip('Backup & Restore'),
        'profile PopupMenuButton': find.byTooltip('Appearance and information'),
      };
      for (final entry in widgets.entries) {
        if (entry.value.evaluate().isEmpty) continue;
        final rect = t.getRect(entry.value.first);
        final left = math.max(0.0, rowRect.left - rect.left);
        final right = math.max(0.0, rect.right - rowRect.right);
        b.writeln(
          '- ${entry.key}: rect=(${rect.left.toStringAsFixed(1)}, ${rect.top.toStringAsFixed(1)}, ${rect.width.toStringAsFixed(1)}×${rect.height.toStringAsFixed(1)}); outside header row left=${left.toStringAsFixed(1)} right=${right.toStringAsFixed(1)}${left > 0 || right > 0 ? ' [FLAG: child extends beyond header Row]' : ''}',
        );
      }
    } else {
      b.writeln('[Header Row not found from Previous month control]');
    }
  }

  final homeShell = find.byType(HomeShell);
  final setupPage = find.byType(QuickSetupPage);
  final dialog = find.byType(Dialog);
  final rootElement = homeShell.evaluate().isNotEmpty
      ? t.element(homeShell.first)
      : setupPage.evaluate().isNotEmpty
          ? t.element(setupPage.first)
          : dialog.evaluate().isNotEmpty
              ? t.element(dialog.first)
              : t.element(find.byType(Scaffold).first);
  const frameworkWrappers = <String>{
    'MediaQuery',
    'Theme',
    'ScrollNotificationObserver',
    'AnimatedPhysicalModel',
    'PhysicalModel',
    'Viewport',
    'SliverPadding',
    'SliverFillRemaining',
    'CustomScrollView',
    'Scrollable',
    'ScrollView',
    'RawGestureDetector',
    'MouseRegion',
    'RepaintBoundary',
    'ClipRect',
    'ClipPath',
    'DefaultSelectionStyle',
    'ProviderScope',
    'UncontrolledProviderScope',
    'HeroControllerScope',
    'RootRestorationScope',
    'InheritedProviderScope',
    'FocusTraversalGroup',
    'Actions',
    'Shortcuts',
    'RestorationScope',
    'InheritedTheme',
    'InheritedWidget',
    'InheritedModel',
    'AnimatedBuilder',
    'StatefulBuilder',
    'CupertinoTheme',
    'InheritedCupertinoTheme',
    'IconTheme',
    'MaterialApp',
    'WidgetsApp',
    'Builder',
    'Directionality',
    'Localizations',
    'DefaultTextStyle',
    'Focus',
    'Semantics',
    'SafeArea',
    'Scaffold',
    'Material',
    'InkWell',
    'Padding',
    'Container',
    'Column',
    'Row',
    'Stack',
    'Positioned',
    'Align',
    'Center',
    'Expanded',
    'Flexible',
    'SizedBox',
    'ConstrainedBox',
    'DecoratedBox',
    'ClipRRect',
    'Card',
    'ListView',
    'SingleChildScrollView',
    'Wrap',
    'Text',
    'Icon',
    'Image',
    'Divider',
    'Spacer',
    'LayoutBuilder',
    'CustomPaint',
    'GestureDetector',
    'Listener',
    'IgnorePointer',
    'Opacity',
    'AnimatedContainer',
    'AnimatedPadding',
    'AnimatedSwitcher',
    'AnimatedSize',
    'IntrinsicHeight',
    'IntrinsicWidth',
    'AspectRatio',
    'FractionallySizedBox',
    'OverflowBox',
    'LimitedBox',
    'Transform',
    'Tooltip',
    'Hero',
    'Navigator',
    'Overlay',
    'OverlayEntry',
    'SliverToBoxAdapter',
    'SliverList',
    'ScrollConfiguration',
    'Scrollbar',
    'PrimaryScrollController',
    'InputDecorator',
    'TextFormField',
    'Form',
    'Radio',
    'Checkbox',
    'Switch',
    'Slider',
    'DropdownButton',
    'PopupMenuButton',
    'NavigationBar',
    'NavigationDestination',
  };
  void outline(Element e, int d) {
    if (d > 5) return;
    final name = e.widget.runtimeType.toString();
    final isFrameworkInternal = name.startsWith('_') ||
        name.startsWith('NotificationListener<') ||
        name.contains('RenderObject') ||
        frameworkWrappers.contains(name);
    if (!isFrameworkInternal) {
      b.writeln('${'  ' * d}- $name');
    }
    e.visitChildren(
      (child) => outline(child, d + (isFrameworkInternal ? 0 : 1)),
    );
  }

  outline(rootElement, 0);
  return b.toString();
}

void contrast(StringBuffer b, String label, Color fg, Color bg) {
  final ratio = contrastRatio(fg, bg);
  b.writeln(
      '- $label: fg=${hex(fg)} bg=${hex(bg)} ratio=${ratio.toStringAsFixed(2)}:1${ratio < 4.5 ? ' [FLAG: below WCAG AA 4.5:1]' : ''}');
}

double contrastRatio(Color a, Color b) {
  final x = luminance(a), y = luminance(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

double luminance(Color c) {
  double f(int v) {
    final x = v / 255;
    return x <= .04045
        ? x / 12.92
        : math.pow((x + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * f(c.red) + .7152 * f(c.green) + .0722 * f(c.blue);
}

String hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

void writeSummary() {
  final root = Directory('docs/ui_snapshots');
  final reports = root.existsSync()
      ? root
          .listSync()
          .whereType<File>()
          .where(
            (file) => file.path.endsWith('.txt'),
          )
          .toList()
      : <File>[];

  final tapTargets = <String, Set<String>>{};
  final decorativeGlyphs = <String, Set<String>>{};
  final contrastPairs = <String, Set<String>>{};
  final layoutIssues = <String, Set<String>>{};

  String screenName(String scenario) {
    if (scenario.startsWith('setup_step_')) return 'setup wizard';
    if (scenario == 'add_transaction_sheet') return 'add transaction';
    if (scenario == 'quick_add_expense_sheet') return 'quick add expense';
    if (scenario == 'profile_menu') return 'profile menu';
    return scenario.replaceAll('_empty', '').replaceAll('_populated', '');
  }

  for (final file in reports) {
    final name = file.uri.pathSegments.last;
    final scenario = name.split('__').first;
    final screen = screenName(scenario);
    tapTargets.putIfAbsent(screen, () => <String>{});
    decorativeGlyphs.putIfAbsent(screen, () => <String>{});
    contrastPairs.putIfAbsent(screen, () => <String>{});
    layoutIssues.putIfAbsent(screen, () => <String>{});

    for (final line in file.readAsLinesSync()) {
      if (line.contains('[FLAG: interactive semantics target below 48×48]')) {
        final parts = line.trim().replaceFirst(RegExp(r'^- '), '').split(' | ');
        final label = parts.isNotEmpty ? parts[0] : 'unlabelled control';
        final role = parts.length > 1 ? parts[1] : 'control';
        tapTargets[screen]!.add('$label ($role)');
      } else if (line.trim().startsWith('- Icon glyph codePoint=')) {
        decorativeGlyphs[screen]!.add(line.trim().split(':').first);
      } else if (line.contains('[FLAG: below WCAG AA]')) {
        final fg = RegExp(r'fg=(#[0-9A-Fa-f]+)').firstMatch(line)?.group(1);
        final bg = RegExp(r'bg=(#[0-9A-Fa-f]+)').firstMatch(line)?.group(1);
        if (fg != null && bg != null) {
          contrastPairs[screen]!.add('$fg on $bg');
        }
      } else if (line.contains('[FLAG: child extends beyond header Row]')) {
        final widget =
            line.trim().replaceFirst(RegExp(r'^- '), '').split(':').first;
        layoutIssues[screen]!.add('Dashboard header child overflow: $widget');
      } else if (line.trim().startsWith('Context:')) {
        final context = line
            .trim()
            .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '#')
            .replaceAll(RegExp(r'\s+'), ' ');
        if (context != 'Context: during layout') {
          layoutIssues[screen]!.add(context);
        }
      } else if (line.startsWith('[FLAG]')) {
        final normalized = line
            .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '#')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        layoutIssues[screen]!.add(normalized);
      }
    }
  }

  final screens = <String>{
    ...tapTargets.keys,
    ...decorativeGlyphs.keys,
    ...contrastPairs.keys,
    ...layoutIssues.keys,
  }.toList()
    ..sort();
  final output = StringBuffer()
    ..writeln('# UI snapshot audit summary')
    ..writeln()
    ..writeln('Generated from ${reports.length} viewport reports.')
    ..writeln('Findings are deduplicated across viewport/theme configurations.')
    ..writeln(
        'Tap-target scoring includes real actionable semantics nodes only; decorative icon glyphs are listed separately in each report.')
    ..writeln()
    ..writeln('## Unique findings by screen')
    ..writeln()
    ..writeln(
        '| Screen | Small actionable controls | Decorative glyphs (not controls) | WCAG AA color pairs | Layout signatures |')
    ..writeln('|---|---:|---:|---:|---:|');

  for (final screen in screens) {
    output.writeln(
      '| $screen | ${tapTargets[screen]?.length ?? 0} | ${decorativeGlyphs[screen]?.length ?? 0} | ${contrastPairs[screen]?.length ?? 0} | ${layoutIssues[screen]?.length ?? 0} |',
    );
  }

  void section(String title, Map<String, Set<String>> values) {
    output.writeln();
    output.writeln('## $title');
    output.writeln();
    for (final screen in screens) {
      final items = values[screen] ?? const <String>{};
      if (items.isEmpty) continue;
      output.writeln('### $screen');
      for (final item in items.toList()..sort()) {
        output.writeln('- $item');
      }
      output.writeln();
    }
  }

  section('Small real controls (unique labels/roles)', tapTargets);
  section('WCAG AA contrast failures (unique foreground/background pairs)',
      contrastPairs);
  section('Layout overflow signatures (deduplicated)', layoutIssues);

  File('docs/ui_snapshots/SUMMARY.md').writeAsStringSync(output.toString());
}
