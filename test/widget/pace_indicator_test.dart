import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/strings/app_strings.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/pace_calculator.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/pace_providers.dart';
import 'package:budget_glass/features/dashboard/presentation/widgets/pace_indicator.dart';
import 'package:budget_glass/features/dashboard/presentation/widgets/plan_health_chip.dart';

PaceCategoryResult categoryResult(PaceStatus? status) => PaceCategoryResult(
      categoryId: 'food',
      name: 'Food',
      limitMinorUnits: status == null ? 0 : 10000,
      spentMinorUnits: 5000,
      fixedBudgetMinorUnits: 0,
      fixedSpentMinorUnits: 0,
      flexibleLimitMinorUnits: status == null ? 0 : 10000,
      flexibleSpentMinorUnits: 5000,
      expectedFlexibleSpentMinorUnits: 3000,
      expectedTotalSpentByNowMinorUnits: 3000,
      status: status,
    );

PaceResult planResult(PlanHealthStatus status) => PaceResult(
      periodStart: DateTime(2026, 12, 1),
      periodEnd: DateTime(2026, 12, 31),
      elapsedDays: 10,
      totalDays: 31,
      categories: [categoryResult(PaceStatus.watch)],
      buckets: const [],
      planHealth: PlanHealthResult(
        status: status,
        drivers: status == PlanHealthStatus.healthy
            ? const []
            : [categoryResult(PaceStatus.watch)],
        safeToSpendOverspent: status == PlanHealthStatus.offTrack,
      ),
    );

void main() {
  for (final entry in <(PaceStatus?, String, IconData)>[
    (PaceStatus.onTrack, AppStrings.paceOnTrack, Icons.check_circle_outline),
    (PaceStatus.watch, AppStrings.paceWatch, Icons.visibility_outlined),
    (PaceStatus.overPace, AppStrings.paceOverPace, Icons.trending_up_rounded),
    (PaceStatus.exceeded, AppStrings.paceExceeded, Icons.warning_amber_rounded),
    (null, AppStrings.paceNoLimit, Icons.remove_circle_outline),
  ]) {
    testWidgets('pace indicator exposes ${entry.$2} with text and icon',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: PaceIndicator(result: categoryResult(entry.$1)),
            ),
          ),
        ),
      );

      expect(find.text(entry.$2), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byIcon(entry.$3), findsOneWidget);
      if (entry.$1 == null) {
        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(bar.value, 0);
      }
    });
  }

  for (final entry in <(PlanHealthStatus, String)>[
    (PlanHealthStatus.healthy, AppStrings.planHealthHealthy),
    (PlanHealthStatus.attention, AppStrings.planHealthAttention),
    (PlanHealthStatus.offTrack, AppStrings.planHealthOffTrack),
  ]) {
    testWidgets('plan health chip shows ${entry.$2}', (tester) async {
      final value = planResult(entry.$1);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paceResultProvider.overrideWith((ref) => Future.value(value)),
          ],
          child: const MaterialApp(
            home: Scaffold(body: PlanHealthChip()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(entry.$2), findsOneWidget);
    });
  }


  testWidgets('plan health chip stays hidden without a positive spending limit',
      (tester) async {
    final value = PaceResult(
      periodStart: DateTime(2026, 12, 1),
      periodEnd: DateTime(2026, 12, 31),
      elapsedDays: 1,
      totalDays: 31,
      categories: [categoryResult(null)],
      buckets: const [],
      planHealth: PlanHealthResult(
        status: PlanHealthStatus.healthy,
        drivers: const [],
        safeToSpendOverspent: false,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          paceResultProvider.overrideWith((ref) => Future.value(value)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: PlanHealthChip()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('plan health chip opens category driver explanation',
      (tester) async {
    final value = planResult(PlanHealthStatus.attention);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          paceResultProvider.overrideWith((ref) => Future.value(value)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: PlanHealthChip()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.planHealthAttention));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.planHealthTitle), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text(AppStrings.planHealthAheadDriver('Food', 'EGP 20')),
        findsOneWidget);
  });
}
