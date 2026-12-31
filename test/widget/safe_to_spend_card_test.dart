import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/safe_to_spend_calculator.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/safe_to_spend_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/widgets/safe_to_spend_card.dart';

SafeToSpendResult result(
        {SafeToSpendStatus status = SafeToSpendStatus.onTrack,
        int safe = 5000,
        int daily = 7000,
        List<UpcomingSafeBill> bills = const []}) =>
    SafeToSpendResult(
      dailyAllowance: daily,
      safeToSpendToday: safe,
      spendingToday: 1000,
      remainingAtStartOfToday: 100000,
      upcomingBills: bills,
      daysLeft: 10,
      status: status,
      spendablePool: 150000,
      spentBeforeToday: 50000,
      buckets: const [],
    );

void main() {
  testWidgets('shows safe-to-spend amount, daily line and status',
      (tester) async {
    final value = result(bills: [
      UpcomingSafeBill(
          ruleId: 'rent',
          title: 'Rent',
          categoryId: 'home',
          amountMinorUnits: 2000,
          date: DateTime(2026, 12, 20))
    ]);
    await tester.pumpWidget(ProviderScope(overrides: [
      safeToSpendResultProvider.overrideWith((ref) => Future.value(value))
    ], child: const MaterialApp(home: Scaffold(body: SafeToSpendCard()))));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.safeToSpendHeadline('EGP 50')), findsOneWidget);
    expect(find.text(AppStrings.safeToSpendSummary('EGP 70', 10, 'EGP 20')),
        findsOneWidget);
    expect(find.text(AppStrings.safeToSpendOnTrack), findsOneWidget);
  });

  testWidgets('keeps the previous card value visible while refreshing',
      (tester) async {
    final refreshTrigger = StateProvider<int>((ref) => 0);
    final pendingRefresh = Completer<SafeToSpendResult>();
    final initial = result(safe: 5000);
    final updated = result(safe: 4000);
    final container = ProviderContainer(overrides: [
      safeToSpendResultProvider.overrideWith((ref) {
        final revision = ref.watch(refreshTrigger);
        return revision == 0 ? Future.value(initial) : pendingRefresh.future;
      }),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: SafeToSpendCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.safeToSpendHeadline('EGP 50')), findsOneWidget);

    container.read(refreshTrigger.notifier).state++;
    await tester.pump();
    expect(find.text(AppStrings.safeToSpendHeadline('EGP 50')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    pendingRefresh.complete(updated);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.safeToSpendHeadline('EGP 40')), findsOneWidget);
  });

  testWidgets('no budget shows setup prompt instead of a negative amount',
      (tester) async {
    final value =
        result(status: SafeToSpendStatus.noBudget, safe: -5000, daily: -4000);
    await tester.pumpWidget(ProviderScope(overrides: [
      safeToSpendResultProvider.overrideWith((ref) => Future.value(value))
    ], child: const MaterialApp(home: Scaffold(body: SafeToSpendCard()))));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.safeToSpendSetupPrompt), findsOneWidget);
    expect(find.textContaining('EGP -'), findsNothing);
  });

  testWidgets('tap opens breakdown with upcoming bill names and dates',
      (tester) async {
    final value = result(bills: [
      UpcomingSafeBill(
          ruleId: 'rent',
          title: 'Rent payment',
          categoryId: 'home',
          amountMinorUnits: 2000,
          date: DateTime(2026, 12, 20))
    ]);
    await tester.pumpWidget(ProviderScope(overrides: [
      safeToSpendResultProvider.overrideWith((ref) => Future.value(value))
    ], child: const MaterialApp(home: Scaffold(body: SafeToSpendCard()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.safeToSpendOnTrack));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.safeToSpendBreakdown), findsOneWidget);
    expect(find.text('Rent payment'), findsOneWidget);
    expect(find.text('Dec 20'), findsOneWidget);
  });
}
