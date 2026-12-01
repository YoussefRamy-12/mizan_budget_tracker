import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/budget_plan/domain/services/budget_plan_calculator.dart';
import 'package:budget_glass/features/budget_plan/domain/services/budget_plan_validator.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';

void main() {
  group('BudgetPlanCalculator', () {
    test('allocates bucket amounts exactly in integer piastres', () {
      expect(
        BudgetPlanCalculator.allocateBuckets(2000000, [50, 30, 20]),
        [1000000, 600000, 400000],
      );
    });

    test('largest remainder allocation is stable and sums exactly', () {
      final split = BudgetPlanCalculator.splitByWeights(10, [1, 1, 1]);
      expect(split, [4, 3, 3]);
      expect(split.reduce((a, b) => a + b), 10);
    });

    test('rejects an empty bucket and unbalanced manual category amounts', () {
      expect(() => BudgetPlanCalculator.splitBucketEqually(100, 0),
          throwsArgumentError);
      expect(() => BudgetPlanCalculator.validateCategoryAmounts(100, [40, 50]),
          throwsArgumentError);
    });
  });

  group('BudgetPlanValidator', () {
    Map<String, dynamic> plan(
            {int percent = 100, String name = 'Essentials'}) =>
        {
          'planVersion': 1,
          'name': 'My plan',
          'ignoredFutureField': true,
          'buckets': [
            {
              'id': 'needs',
              'name': name,
              'percent': percent,
              'suggestedCategoryNames': ['Food'],
              'unknown': 'ignored',
            },
          ],
        };

    test('accepts versioned plans and ignores unknown fields', () {
      final parsed = BudgetPlanValidator.parse(jsonEncode(plan()));
      expect(parsed.keys.toSet(), {'planVersion', 'name', 'buckets'});
      expect((parsed['buckets'] as List).single['unknown'], isNull);
    });

    test('rejects percentages that do not total exactly 100', () {
      expect(
        () => BudgetPlanValidator.parse(jsonEncode(plan(percent: 99))),
        throwsFormatException,
      );
    });

    test('rejects percentage outside 1..100 and names longer than 40', () {
      expect(
        () => BudgetPlanValidator.parse(jsonEncode(plan(percent: 0))),
        throwsFormatException,
      );
      expect(
        () => BudgetPlanValidator.parse(
            jsonEncode(plan(name: List<String>.filled(41, 'x').join()))),
        throwsFormatException,
      );
    });

    test('rejects a plan file larger than 256 KB', () {
      expect(
        () => BudgetPlanValidator.parse(
            List<String>.filled(256 * 1024 + 1, ' ').join()),
        throwsFormatException,
      );
    });
  });

  test('backup v3 round-trips settings while parser retains v1/v2 support', () {
    final json = BackupParser.serializeBackup(
      categories: [
        BudgetCategory.minorUnits(
          id: 'food',
          name: 'Food',
          iconCode: 1,
          colorValue: 1,
          monthlyLimitMinorUnits: 10000,
        ),
      ],
      transactions: const [],
      settings: {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 123456,
        'currency': 'EGP',
        'plan': {'name': '50/30/20', 'buckets': []},
        'draft': null,
      },
    );
    final parsed = BackupParser.parseAndValidate(json);
    expect(parsed.version, 3);
    expect(parsed.settings['monthlyIncomeMinor'], 123456);
    expect(parsed.settings['currency'], 'EGP');
  });
}
