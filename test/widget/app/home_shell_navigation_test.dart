import 'package:budget_glass/app/app_tab.dart';
import 'package:budget_glass/app/home_shell.dart';
import 'package:budget_glass/core/theme/app_theme.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/safe_to_spend_providers.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/recurring/presentation/pages/recurring_page.dart';
import 'package:budget_glass/features/recurring/presentation/providers/recurring_providers.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _fixedNow = DateTime(2026, 12, 7, 12);
const _category = BudgetCategory.minorUnits(
  id: 'utilities',
  name: 'Utilities',
  iconCode: 0xe0b0,
  colorValue: 0xFF8E7FFF,
  monthlyLimitMinorUnits: 100000,
);

final _dueSoonRule = RecurringRule(
  id: 'internet-bill',
  type: TxType.expense,
  amountMinorUnits: 25000,
  categoryId: 'utilities',
  title: 'Internet bill',
  frequency: RecurrenceFrequency.weekly,
  startDate: DateTime(2026, 12, 1),
  lastPostedDate: DateTime(2026, 12, 1),
);

class _FakeCategories extends CategoryListNotifier {
  @override
  Future<List<BudgetCategory>> build() async => const [_category];
}

class _FakeTransactions extends TransactionListNotifier {
  @override
  Future<List<MoneyTransaction>> build() async => [];
}

class _FakeRecurringRules extends RecurringRulesNotifier {
  @override
  Future<List<RecurringRule>> build() async => [_dueSoonRule];
}

Future<void> _pumpHomeShell(
  WidgetTester tester, {
  required Size size,
  AppTab initialTab = AppTab.home,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWith((ref) => preferences),
        currentTabProvider.overrideWith((ref) => initialTab),
        safeToSpendClockProvider.overrideWith((ref) => () => _fixedNow),
        categoryListNotifierProvider.overrideWith(_FakeCategories.new),
        transactionListNotifierProvider.overrideWith(_FakeTransactions.new),
        recurringRulesProvider.overrideWith(_FakeRecurringRules.new),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(Brightness.light),
        home: const HomeShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('HomeShell navigation', () {
    testWidgets('phone bottom navigation has exactly five destinations',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.buildTheme(Brightness.light),
        home: Scaffold(
          bottomNavigationBar: AppTabNavigationBar(
            selectedTab: AppTab.home,
            onSelected: (_) {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final navigation = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );
      expect(
        navigation.destinations
            .cast<NavigationDestination>()
            .map((destination) => destination.label)
            .toList(),
        [
          AppTab.home.label,
          AppTab.activity.label,
          AppTab.budgets.label,
          AppTab.goals.label,
          AppTab.analysis.label,
        ],
      );
      expect(navigation.destinations, hasLength(5));
      expect(find.text('Recurring'), findsNothing);
    });

    testWidgets('wide side navigation matches the same five destinations',
        (tester) async {
      await _pumpHomeShell(
        tester,
        size: const Size(1280, 800),
        initialTab: AppTab.budgets,
      );

      expect(find.byType(NavigationBar), findsNothing);
      for (final tab in AppTab.values) {
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('app-tab-side-navigation')),
            matching: find.text(tab.label),
          ),
          findsOneWidget,
        );
      }
      expect(find.text('Recurring'), findsNothing);
    });

    testWidgets(
        'Budgets recurring bills entry pushes RecurringPage and keeps due soon indicator',
        (tester) async {
      await _pumpHomeShell(
        tester,
        size: const Size(375, 812),
        initialTab: AppTab.budgets,
      );

      final entry = find.byKey(const ValueKey('recurring-bills-entry'));
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.byType(RecurringPage), findsOneWidget);
      expect(find.text('Internet bill'), findsOneWidget);
      expect(find.text('Due soon'), findsOneWidget);
    });

    testWidgets('profile menu recurring bills entry pushes RecurringPage',
        (tester) async {
      await _pumpHomeShell(
        tester,
        size: const Size(375, 812),
        initialTab: AppTab.budgets,
      );

      await tester.tap(find.byTooltip('Profile menu'));
      await tester.pumpAndSettle();
      expect(find.text('Recurring bills'), findsNWidgets(2));
      await tester.tap(find.text('Recurring bills').last);
      await tester.pumpAndSettle();

      expect(find.byType(RecurringPage), findsOneWidget);
      expect(find.text('Internet bill'), findsOneWidget);
      expect(find.text('Due soon'), findsOneWidget);
    });
  });
}
