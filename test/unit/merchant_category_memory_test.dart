import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/services/merchant_category_memory.dart';

final now = DateTime(2026, 12, 7);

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
  String note, {
  DateTime? date,
  TxType type = TxType.expense,
  String title = '',
}) =>
    MoneyTransaction.minorUnits(
      id: id,
      title: title.isEmpty ? note : title,
      categoryId: categoryId,
      amountMinorUnits: 1000,
      type: type,
      date: date ?? now,
      note: note,
    );

Future<MerchantCategoryMemoryIndex> buildIndex(
  List<MoneyTransaction> transactions, {
  List<BudgetCategory>? categories,
  DateTime? clock,
}) =>
    MerchantCategoryMemoryIndex.build(
      transactions: transactions,
      categories: categories ??
          [category('food', 'Groceries'), category('transport', 'Transport')],
      now: clock ?? now,
    );

void main() {
  group('MerchantCategoryMemoryIndex normalization', () {
    test('folds Arabic letter variants and strips diacritics and tatweel', () {
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant(
            'أَحْمَد إِسْلَام آمال هُدى مدرسة'),
        'احمد اسلام امال هدي مدرسه',
      );
    });

    test('normalizes Arabic-Indic digits then drops digit runs', () {
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant('Metro ١٢٣٤٥ Cairo'),
        'metro cairo',
      );
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant('Metro ۱۲۳ Cairo'),
        'metro cairo',
      );
    });

    test('removes punctuation, reference tokens and reference values', () {
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant(
            'Starbucks, Cairo! Ref: AB123456 RRN 987654'),
        'starbucks cairo',
      );
    });

    test('strips country suffix and ATM terminal numbers', () {
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant(
            'Acme ATM Terminal 123456 EG'),
        'acme',
      );
    });

    test('strips common processor prefixes', () {
      expect(
        MerchantCategoryMemoryIndex.normalizeMerchant(
            'POS - VISA: Starbucks Cairo'),
        'starbucks cairo',
      );
    });

    test('ignores notes shorter than three normalized characters', () async {
      final index = await buildIndex([
        expense('short', 'food', 'A1'),
      ]);
      expect(index.suggest('A1').confidence, MerchantCategoryConfidence.none);
    });
  });

  group('MerchantCategoryMemoryIndex matching', () {
    test('exact normalized matches take precedence over token matches',
        () async {
      final index = await buildIndex([
        expense('exact-1', 'food', 'Coffee House'),
        expense('exact-2', 'food', 'Coffee House'),
        expense('long-1', 'transport', 'Coffee House Downtown'),
        expense('long-2', 'transport', 'Coffee House Downtown'),
        expense('long-3', 'transport', 'Coffee House Downtown'),
      ]);

      final suggestion = index.suggest('COFFEE HOUSE');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.category?.id, 'food');
      expect(suggestion.matchCount, 2);
    });

    test('token matching accepts all shorter tokens in the longer key',
        () async {
      final index = await buildIndex([
        expense('one', 'food', 'Starbucks Cairo Airport Kiosk'),
        expense('two', 'food', 'Starbucks Cairo Airport Kiosk'),
      ]);
      final suggestion = index.suggest('Cairo Starbucks');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.category?.id, 'food');
    });

    test('single token cafe does not match a longer cafe description',
        () async {
      final index = await buildIndex([
        expense('one', 'food', 'Cafe Cairo Airport Kiosk'),
        expense('two', 'food', 'Cafe Cairo Airport Kiosk'),
      ]);
      final suggestion = index.suggest('cafe');
      expect(suggestion.confidence, MerchantCategoryConfidence.none);
      expect(suggestion.candidates, isEmpty);
    });
  });

  group('MerchantCategoryMemoryIndex confidence', () {
    test('two matching expenses in one category are confident', () async {
      final index = await buildIndex([
        expense('one', 'food', 'Metro Market'),
        expense('two', 'food', 'Metro Market'),
      ]);
      final suggestion = index.suggest('Metro Market');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.matchCount, 2);
    });

    test('one prior expense is tentative', () async {
      final index = await buildIndex([
        expense('one', 'food', 'Corner Cafe'),
      ]);
      final suggestion = index.suggest('Corner Cafe');
      expect(suggestion.confidence, MerchantCategoryConfidence.tentative);
      expect(suggestion.category?.id, 'food');
      expect(suggestion.matchCount, 1);
    });

    test('no history returns no suggestion', () async {
      final index = await buildIndex([]);
      expect(index.suggest('Unknown Merchant').confidence,
          MerchantCategoryConfidence.none);
    });

    test(
        '50/50 conflicting history returns no confident suggestion and top two',
        () async {
      final index = await buildIndex([
        expense('food', 'food', 'Mixed Merchant'),
        expense('transport', 'transport', 'Mixed Merchant'),
      ]);
      final suggestion = index.suggest('Mixed Merchant');
      expect(suggestion.confidence, MerchantCategoryConfidence.none);
      expect(suggestion.candidates.map((c) => c.category.name).toList(),
          ['Groceries', 'Transport']);
    });

    test('70/30 weighted history clears the 60 percent threshold', () async {
      final index = await buildIndex([
        for (var i = 0; i < 7; i++)
          expense('food-$i', 'food', 'Weighted Merchant'),
        for (var i = 0; i < 3; i++)
          expense('transport-$i', 'transport', 'Weighted Merchant'),
      ]);
      final suggestion = index.suggest('Weighted Merchant');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.category?.id, 'food');
      expect(suggestion.matchCount, 7);
    });

    test('recent matches outweigh a larger count of old matches', () async {
      final index = await buildIndex([
        for (var i = 0; i < 3; i++)
          expense(
            'old-$i',
            'food',
            'Recency Merchant',
            date: now.subtract(const Duration(days: 120)),
          ),
        for (var i = 0; i < 2; i++)
          expense(
            'recent-$i',
            'transport',
            'Recency Merchant',
            date: now.subtract(const Duration(days: 2)),
          ),
      ]);
      final suggestion = index.suggest('Recency Merchant');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.category?.id, 'transport');
    });
  });

  group('MerchantCategoryMemoryIndex filtering and correction', () {
    test('ignores income and deleted category IDs', () async {
      final index = await buildIndex(
        [
          expense('income', 'food', 'Filtered Merchant', type: TxType.income),
          expense('deleted', 'deleted-category', 'Filtered Merchant'),
        ],
        categories: [category('food', 'Groceries')],
      );
      expect(index.suggest('Filtered Merchant').confidence,
          MerchantCategoryConfidence.none);
    });

    test('includes the exact 12-month boundary and excludes one day older',
        () async {
      final index = await buildIndex([
        expense(
          'boundary',
          'food',
          'Boundary Merchant',
          date: DateTime(2025, 12, 7),
        ),
        expense(
          'too-old',
          'transport',
          'Boundary Merchant',
          date: DateTime(2025, 12, 6),
        ),
      ]);
      final suggestion = index.suggest('Boundary Merchant');
      expect(suggestion.confidence, MerchantCategoryConfidence.tentative);
      expect(suggestion.category?.id, 'food');
      expect(suggestion.matchCount, 1);
    });

    test('saving a correction in another category changes the next suggestion',
        () async {
      final original = [
        expense('old-food', 'food', 'Corrected Merchant'),
        expense('old-transport', 'transport', 'Corrected Merchant'),
      ];
      final before = await buildIndex(original);
      expect(before.suggest('Corrected Merchant').confidence,
          MerchantCategoryConfidence.none);

      final afterSave = [
        ...original,
        expense('user-correction', 'transport', 'Corrected Merchant'),
      ];
      final after = await buildIndex(afterSave);
      final suggestion = after.suggest('Corrected Merchant');
      expect(suggestion.confidence, MerchantCategoryConfidence.confident);
      expect(suggestion.category?.id, 'transport');
      expect(suggestion.matchCount, 2);
    });
  });

  test('builds a 50,000-transaction index within a generous sanity budget',
      () async {
    String suffix(int value) {
      var remaining = value;
      final result = StringBuffer();
      do {
        result.writeCharCode(97 + remaining % 26);
        remaining ~/= 26;
      } while (remaining > 0);
      return result.toString();
    }

    final transactions = List<MoneyTransaction>.generate(
      50000,
      (i) => expense('bulk-$i', 'food', 'Imported Market ${suffix(i)}'),
      growable: false,
    );
    final stopwatch = Stopwatch()..start();
    final index = await buildIndex(transactions);
    final suggestion = index.suggest('Imported');
    stopwatch.stop();

    expect(suggestion.confidence, MerchantCategoryConfidence.confident);
    expect(suggestion.matchCount, 50000);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
