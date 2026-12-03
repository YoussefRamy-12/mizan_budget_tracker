import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/recurring/presentation/pages/recurring_page.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('add-rule flow persists a new recurring expense', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final state = await storage.loadState();
    await storage.saveState(state.copyWith(categories: const [
      BudgetCategory.minorUnits(
        id: 'food',
        name: 'Food',
        iconCode: 1,
        colorValue: 1,
        monthlyLimitMinorUnits: 0,
      ),
    ]));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: RecurringPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add rule'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Rent');
    await tester.enterText(find.byType(TextField).at(1), '5000');
    await tester.tap(find.text('Save rule'));
    await tester.pumpAndSettle();

    final saved = await storage.loadState();
    expect(saved.recurringRules, hasLength(1));
    expect(saved.recurringRules.single.title, 'Rent');
    expect(saved.recurringRules.single.amountMinorUnits, 500000);
  });
}
