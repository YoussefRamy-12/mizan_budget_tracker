import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_category_suggester.dart';

BudgetCategory category(String id, String name) => BudgetCategory.minorUnits(
      id: id,
      name: name,
      iconCode: 0,
      colorValue: 0,
      monthlyLimitMinorUnits: 100000,
    );

MoneyTransaction expense(
  String id,
  String categoryId,
  DateTime date, {
  TxType type = TxType.expense,
}) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: id,
      categoryId: categoryId,
      amountMinorUnits: 100,
      type: type,
      date: date,
    );

void main() {
  const plan = <String, dynamic>{
    'buckets': [
      {
        'categoryIds': ['b', 'a']
      },
    ],
  };

  group('QuickAddCategorySuggester', () {
    test('recency can outrank a higher transaction frequency', () {
      final today = DateTime(2026, 12, 6);
      final ranked = QuickAddCategorySuggester.suggest(
        categories: [
          category('frequent', 'Frequent'),
          category('recent', 'Recent'),
        ],
        transactions: [
          expense('f1', 'frequent', today.subtract(const Duration(days: 59))),
          expense('f2', 'frequent', today.subtract(const Duration(days: 59))),
          expense('f3', 'frequent', today.subtract(const Duration(days: 59))),
          expense('r1', 'recent', today),
        ],
        now: today,
        plan: null,
      );
      expect(ranked.map((c) => c.id).toList(), ['recent', 'frequent']);
    });

    test('ties are resolved alphabetically by category name', () {
      final today = DateTime(2026, 12, 6);
      final ranked = QuickAddCategorySuggester.suggest(
        categories: [
          category('z', 'Zeta'),
          category('a', 'Alpha'),
        ],
        transactions: [
          expense('z1', 'z', today),
          expense('a1', 'a', today),
        ],
        now: today,
        plan: null,
      );
      expect(ranked.map((c) => c.name).toList(), ['Alpha', 'Zeta']);
    });

    test('new users see categories in persisted plan order', () {
      final ranked = QuickAddCategorySuggester.suggest(
        categories: [
          category('a', 'Alpha'),
          category('b', 'Beta'),
          category('c', 'Gamma'),
        ],
        transactions: const [],
        now: DateTime(2026, 12, 6),
        plan: plan,
      );
      expect(ranked.map((c) => c.id).toList(), ['b', 'a', 'c']);
    });

    test('deleted or archived category ids are never suggested', () {
      final ranked = QuickAddCategorySuggester.suggest(
        categories: [category('active', 'Active')],
        transactions: [
          expense('old-archived', 'archived', DateTime(2026, 12, 6)),
          expense('active-tx', 'active', DateTime(2026, 12, 6)),
        ],
        now: DateTime(2026, 12, 6),
        plan: null,
      );
      expect(ranked.map((c) => c.id).toList(), ['active']);
    });

    test('ignores income, future activity, and activity older than 60 days',
        () {
      final today = DateTime(2026, 12, 6);
      final ranked = QuickAddCategorySuggester.suggest(
        categories: [
          category('a', 'Alpha'),
          category('b', 'Beta'),
        ],
        transactions: [
          expense('income', 'a', today, type: TxType.income),
          expense('future', 'a', today.add(const Duration(days: 1))),
          expense('old', 'a', today.subtract(const Duration(days: 60))),
        ],
        now: today,
        plan: plan,
      );
      expect(ranked.map((c) => c.id).toList(), ['b', 'a']);
    });
  });
}
