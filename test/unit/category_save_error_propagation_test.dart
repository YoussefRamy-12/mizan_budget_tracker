import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  test('category add propagates storage failures instead of swallowing them',
      () async {
    final storage = _FailingStorage();
    final container = ProviderContainer(overrides: [
      budgetStorageDataSourceProvider.overrideWithValue(storage),
    ]);
    addTearDown(container.dispose);

    await container.read(categoryListNotifierProvider.future);
    final category = BudgetCategory(
      id: 'travel',
      name: 'Travel',
      iconCode: 1,
      colorValue: 1,
    );

    await expectLater(
      container
          .read(categoryListNotifierProvider.notifier)
          .addCategory(category),
      throwsA(isA<StateError>()),
    );
    expect(container.read(categoryListNotifierProvider).hasValue, isTrue);
  });

  test('category budget update propagates storage failures', () async {
    final storage = _FailingStorage();
    final container = ProviderContainer(overrides: [
      budgetStorageDataSourceProvider.overrideWithValue(storage),
    ]);
    addTearDown(container.dispose);

    await container.read(categoryListNotifierProvider.future);
    await expectLater(
      container
          .read(categoryListNotifierProvider.notifier)
          .updateLimit('food', 25000),
      throwsA(isA<StateError>()),
    );
    expect(container.read(categoryListNotifierProvider).hasValue, isTrue);
  });
}

class _FailingStorage implements BudgetStorageDataSource {
  final category = BudgetCategory(
    id: 'food',
    name: 'Food',
    iconCode: 1,
    colorValue: 1,
  );

  @override
  Future<BudgetStoredState> loadState() async => BudgetStoredState(
        categories: [category],
        transactions: const [],
      );

  @override
  Future<void> saveState(BudgetStoredState state) async {
    throw StateError('Simulated browser storage write failure');
  }
}
