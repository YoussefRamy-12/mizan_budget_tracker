import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/dashboard/domain/calculations/safe_to_spend_calculator.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_preview_calculator.dart';

void main() {
  const categories = [
    BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 0,
      colorValue: 0,
      monthlyLimitMinorUnits: 310000,
    ),
  ];
  const plan = <String, dynamic>{
    'buckets': [
      {
        'id': 'needs',
        'name': 'Needs',
        'type': 'spending',
        'categoryIds': ['food'],
      },
    ],
  };

  SafeToSpendResult calculate({
    required int hypothetical,
    Map<String, dynamic>? selectedPlan = plan,
  }) =>
      SafeToSpendCalculator(clock: () => DateTime(2026, 12, 6)).calculate(
        categories: categories,
        transactions: const [],
        recurringRules: const [],
        plan: selectedPlan,
        hypotheticalExpenseMinorUnits: hypothetical,
      );

  test('shows remaining allowance after the hypothetical expense', () {
    final preview = QuickAddPreviewCalculator.fromSafeToSpend(
      calculate(hypothetical: 5000),
    );
    expect(preview, isNotNull);
    expect(preview!.isOverAllowance, isFalse);
    expect(preview.leftMinorUnits, 210000);
  });

  test('shows an over-allowance amount without blocking the expense', () {
    final preview = QuickAddPreviewCalculator.fromSafeToSpend(
      calculate(hypothetical: 400000),
    );
    expect(preview, isNotNull);
    expect(preview!.isOverAllowance, isTrue);
    expect(preview.overByMinorUnits, 90000);
  });

  test('hides the preview when no spending budget is configured', () {
    expect(
      QuickAddPreviewCalculator.fromSafeToSpend(
        calculate(hypothetical: 5000, selectedPlan: {
          'buckets': [
            {
              'type': 'saving',
              'categoryIds': ['food'],
            },
          ],
        }),
      ),
      isNull,
    );
  });
}
