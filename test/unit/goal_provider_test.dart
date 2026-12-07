import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/goals/presentation/providers/goal_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('active progress provider excludes archived goals', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final state = await storage.loadState();
    final category = BudgetCategory.minorUnits(
      id: 'savings',
      name: 'Savings',
      iconCode: 1,
      colorValue: 1,
      monthlyLimitMinorUnits: 0,
    );
    final settings = {
      'setupCompleted': true,
      'setupStep': 'finish',
      'monthlyIncomeMinor': 100000,
      'currency': 'EGP',
      'plan': {
        'name': 'Plan',
        'buckets': [
          {
            'id': 'saving',
            'name': 'Saving',
            'type': 'saving',
            'percentage': 100,
            'categoryIds': ['savings']
          },
        ],
      },
      'draft': null,
    };
    await storage.saveState(state.copyWith(
      categories: [category],
      goals: [
        Goal(
          id: 'active',
          name: 'Active',
          targetPiastres: 10000,
          categoryId: 'savings',
          createdAt: DateTime(2026, 1, 1),
        ),
        Goal(
          id: 'archived',
          name: 'Archived',
          targetPiastres: 10000,
          categoryId: 'savings',
          createdAt: DateTime(2026, 1, 1),
          isArchived: true,
        ),
      ],
      settings: settings,
    ));

    final container = ProviderContainer(overrides: [
      budgetStorageDataSourceProvider.overrideWithValue(storage),
      storageChangesProvider.overrideWith((ref) => const Stream<int>.empty()),
      goalClockProvider.overrideWithValue(() => DateTime(2026, 1, 15)),
    ]);
    addTearDown(container.dispose);

    final all = await container.read(allGoalProgressProvider.future);
    expect(all, hasLength(2));
    final active = container.read(activeGoalProgressProvider).valueOrNull!;
    expect(active.map((item) => item.goal.id), ['active']);
  });
}
