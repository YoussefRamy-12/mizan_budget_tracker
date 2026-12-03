import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget_glass/features/data_protection/presentation/providers/data_protection_providers.dart';
import 'package:budget_glass/features/data_protection/presentation/widgets/data_protection_banners.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget createHarness(
    SharedPreferences prefs, {
    int transactions = 0,
  }) {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: DataProtectionBanners(
            transactionCount: transactions,
            onOpenBackup: () {},
          ),
        ),
      ),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows first-launch notice until dismissed', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(createHarness(prefs));

    expect(find.text('Keep your financial data safe'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();

    expect(find.text('Keep your financial data safe'), findsNothing);
    expect(prefs.getBool(firstLaunchDismissedKey), isTrue);
  });

  testWidgets('shows reminder when transactions exist without a backup',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await tester.pumpWidget(createHarness(prefs, transactions: 2));

    expect(find.text('It’s time to back up your data'), findsOneWidget);
    expect(
      find.textContaining('have not exported a backup yet'),
      findsOneWidget,
    );
  });

  testWidgets('does not remind when there are no transactions or backup',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await tester.pumpWidget(createHarness(prefs));

    expect(find.text('It’s time to back up your data'), findsNothing);
  });

  testWidgets('snoozes a reminder for seven days', (tester) async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await tester.pumpWidget(createHarness(prefs, transactions: 1));

    await tester.tap(find.text('Remind me in 7 days'));
    await tester.pumpAndSettle();

    expect(find.text('It’s time to back up your data'), findsNothing);
    final snoozedUntil =
        DateTime.parse(prefs.getString(backupReminderSnoozedUntilKey)!);
    expect(
      snoozedUntil.isAfter(now.add(backupReminderSnoozeDuration)),
      isTrue,
    );
    expect(
      snoozedUntil.isBefore(
        now.add(backupReminderSnoozeDuration).add(const Duration(seconds: 1)),
      ),
      isTrue,
    );
  });

  testWidgets('does not remind after a recent successful backup',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await prefs.setString(
      lastSuccessfulBackupKey,
      DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
    );
    await tester.pumpWidget(createHarness(prefs, transactions: 3));

    expect(find.text('It’s time to back up your data'), findsNothing);
  });

  testWidgets('does not remind before thirty days', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await prefs.setString(
      lastSuccessfulBackupKey,
      DateTime.now()
          .subtract(const Duration(days: 30))
          .add(const Duration(minutes: 1))
          .toIso8601String(),
    );
    await tester.pumpWidget(createHarness(prefs, transactions: 1));

    expect(find.text('It’s time to back up your data'), findsNothing);
  });

  testWidgets('reminds when the last backup is older than thirty days',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await prefs.setString(
      lastSuccessfulBackupKey,
      DateTime.now().subtract(const Duration(days: 31)).toIso8601String(),
    );
    await tester.pumpWidget(createHarness(prefs, transactions: 1));

    expect(find.text('It’s time to back up your data'), findsOneWidget);
  });

  testWidgets(
    'does not remind about an old backup when there are no transactions',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(firstLaunchDismissedKey, true);
      await prefs.setString(
        lastSuccessfulBackupKey,
        DateTime.now().subtract(const Duration(days: 60)).toIso8601String(),
      );
      await tester.pumpWidget(createHarness(prefs, transactions: 0));

      expect(find.text('It’s time to back up your data'), findsNothing);
    },
  );

  testWidgets('records the timestamp after a successful export',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(firstLaunchDismissedKey, true);
    await tester.pumpWidget(createHarness(prefs, transactions: 1));

    final exportedAt = DateTime.now();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DataProtectionBanners)),
    );
    await container
        .read(dataProtectionControllerProvider.notifier)
        .recordSuccessfulBackupExport(at: exportedAt);
    await tester.pumpAndSettle();

    expect(find.text('It’s time to back up your data'), findsNothing);
    expect(
      DateTime.parse(prefs.getString(lastSuccessfulBackupKey)!),
      exportedAt,
    );
    final stored =
        await container.read(budgetStorageDataSourceProvider).loadState();
    expect(
      DateTime.parse(stored.settings['lastBackupExportedAt'] as String),
      exportedAt,
    );
  });
}
