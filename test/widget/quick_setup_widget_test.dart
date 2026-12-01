import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/onboarding/presentation/pages/quick_setup_gate.dart';
import 'package:budget_glass/features/onboarding/presentation/pages/quick_setup_page.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<SharedPreferences> preferences() => SharedPreferences.getInstance();

  Widget gate(SharedPreferences prefs) => ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(home: QuickSetupGate()),
      );

  Future<void> tapVisibleText(WidgetTester tester, String value) async {
    final finder = find.text(value);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('fresh browser shows welcome and has no demo data',
      (tester) async {
    final prefs = await preferences();
    await tester.pumpWidget(gate(prefs));
    await tester.pumpAndSettle();

    expect(find.text('A clearer picture of your money.'), findsOneWidget);
    expect(find.text('I already have a backup'), findsOneWidget);
    expect(
      prefs.getString(SharedPreferencesBudgetDataSource.storageKey),
      isNull,
    );
  });

  testWidgets('refresh at Review resumes wizard and does not auto-complete',
      (tester) async {
    final prefs = await preferences();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final state = await storage.loadState();
    await storage.saveState(state.copyWith(settings: {
      ...state.settings,
      'setupCompleted': false,
      'setupStep': 'review',
      'draft': {
        'step': 5,
        'planName': '50/30/20',
        'income': '20000',
        'buckets': [
          {
            'id': 'needs',
            'name': 'Needs',
            'percentage': 50,
            'type': 'spending',
            'categories': [
              {'name': 'Food', 'amountMinor': 0}
            ],
          },
          {
            'id': 'wants',
            'name': 'Wants',
            'percentage': 30,
            'type': 'spending',
            'categories': [
              {'name': 'Fun', 'amountMinor': 0}
            ],
          },
          {
            'id': 'savings',
            'name': 'Savings',
            'percentage': 20,
            'type': 'saving',
            'categories': [
              {'name': 'Savings', 'amountMinor': 0}
            ],
          },
        ],
      },
    }));

    await tester.pumpWidget(gate(prefs));
    await tester.pumpAndSettle();

    expect(find.text('Review your limits'), findsOneWidget);
    final refreshed = await storage.loadState();
    expect(refreshed.settings['setupCompleted'], isFalse);
    expect((refreshed.settings['draft'] as Map)['step'], 5);
  });

  testWidgets('invalid percentages prevent leaving Customize', (tester) async {
    final prefs = await preferences();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MaterialApp(
        home: QuickSetupPage(settings: {
          'setupCompleted': false,
          'setupStep': 'customize',
          'monthlyIncomeMinor': 2000000,
          'currency': 'EGP',
          'plan': null,
          'draft': {
            'step': 4,
            'planName': 'Custom',
            'income': '20000',
            'buckets': [
              {
                'id': 'a',
                'name': 'Needs',
                'percentage': 70,
                'type': 'spending',
                'categories': [
                  {'name': 'Food', 'amountMinor': 0}
                ],
              },
              {
                'id': 'b',
                'name': 'Wants',
                'percentage': 20,
                'type': 'spending',
                'categories': [
                  {'name': 'Fun', 'amountMinor': 0}
                ],
              },
            ],
          },
        }),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Customize your buckets'), findsOneWidget);
    await tapVisibleText(tester, 'Continue');
    expect(find.textContaining('total exactly 100%'), findsOneWidget);
    expect(find.text('Customize your buckets'), findsOneWidget);
  });

  testWidgets(
      'stored v2 payload auto-completes once even with empty categories',
      (tester) async {
    final raw = jsonEncode({
      'schemaVersion': 2,
      'categories': [],
      'transactions': [],
    });
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBudgetDataSource.storageKey: raw,
    });
    final prefs = await preferences();

    await tester.pumpWidget(gate(prefs));
    await tester.pumpAndSettle();

    final payload = jsonDecode(prefs.getString(
      SharedPreferencesBudgetDataSource.storageKey,
    )!) as Map<String, dynamic>;
    expect((payload['settings'] as Map)['setupCompleted'], isTrue);
    expect(find.text('A clearer picture of your money.'), findsNothing);
  });
  testWidgets('happy path commits categories and setup completion together',
      (tester) async {
    final prefs = await preferences();
    await tester.pumpWidget(gate(prefs));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '20000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tapVisibleText(tester, 'Finish setup');

    final payload = jsonDecode(prefs.getString(
      SharedPreferencesBudgetDataSource.storageKey,
    )!) as Map<String, dynamic>;
    final settings = payload['settings'] as Map<String, dynamic>;
    final categories = payload['categories'] as List;
    expect(settings['setupCompleted'], isTrue);
    expect(categories, hasLength(3));
    expect(
      categories.fold<int>(
          0,
          (sum, item) =>
              sum + ((item as Map<String, dynamic>)['monthlyLimit'] as int)),
      2000000,
    );
  });

  testWidgets('backup action is available from the first welcome screen',
      (tester) async {
    final prefs = await preferences();
    await tester.pumpWidget(gate(prefs));
    await tester.pumpAndSettle();

    await tapVisibleText(tester, 'I already have a backup');
    expect(find.text('Data Backup & Restore'), findsOneWidget);
    expect(find.text('Restore Backup'), findsOneWidget);
  });
}
