import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/recurring/data/repositories/recurring_repository_impl.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late SharedPreferencesBudgetDataSource storage;
  late RecurringRepositoryImpl repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = SharedPreferencesBudgetDataSource(prefs);
    repository = RecurringRepositoryImpl(storage);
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
  });

  RecurringRule makeRule(DateTime start) => RecurringRule(
        id: 'rule-id',
        type: TxType.expense,
        amountMinorUnits: 2500,
        categoryId: 'food',
        title: 'Monthly coffee',
        frequency: RecurrenceFrequency.daily,
        startDate: start,
        lastPostedDate: start.subtract(const Duration(days: 1)),
      );

  test('running catch-up twice creates one deterministic transaction',
      () async {
    await repository.saveRule(makeRule(DateTime(2026, 12, 1)));
    await repository.processDue(today: DateTime(2026, 12, 3));
    await repository.processDue(today: DateTime(2026, 12, 3));

    final state = await storage.loadState();
    expect(state.transactions, hasLength(3));
    expect(
      state.transactions.map((item) => item.id).toSet(),
      hasLength(3),
    );
    expect(
        state.transactions.every((item) => item.recurringRuleId == 'rule-id'),
        isTrue);
    expect(state.transactions.map((item) => item.occurrenceDate).toSet(),
        hasLength(3));
  });

  test('concurrent catch-up uses deterministic IDs without duplicate rows',
      () async {
    await repository.saveRule(makeRule(DateTime(2026, 12, 1)));
    await Future.wait([
      repository.processDue(today: DateTime(2026, 12, 3)),
      repository.processDue(today: DateTime(2026, 12, 3)),
    ]);

    final state = await storage.loadState();
    final ids = state.transactions.map((item) => item.id).toList();
    expect(ids, hasLength(3));
    expect(ids.toSet(), hasLength(3));
  });

  test('resume skips paused dates and catches up from today only', () async {
    await repository.saveRule(makeRule(DateTime(2026, 12, 1)));
    await repository.setPaused('rule-id', true, today: DateTime(2026, 12, 2));
    await repository.processDue(today: DateTime(2026, 12, 5));
    await repository.setPaused('rule-id', false, today: DateTime(2026, 12, 5));
    await repository.processDue(today: DateTime(2026, 12, 5));

    final state = await storage.loadState();
    expect(
      state.transactions.map((item) => item.occurrenceDate).toSet(),
      {DateTime(2026, 12, 5)},
    );
  });

  test('deleting a rule keeps posted transactions by default', () async {
    await repository.saveRule(makeRule(DateTime(2026, 12, 1)));
    await repository.processDue(today: DateTime(2026, 12, 1));
    await repository.deleteRule('rule-id');
    final state = await storage.loadState();
    expect(state.recurringRules, isEmpty);
    expect(state.transactions, hasLength(1));
  });
}
