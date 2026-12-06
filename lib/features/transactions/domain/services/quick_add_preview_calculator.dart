import '../../../dashboard/domain/calculations/safe_to_spend_calculator.dart';

class QuickAddPreview {
  const QuickAddPreview({
    required this.leftMinorUnits,
    required this.overByMinorUnits,
  });

  final int leftMinorUnits;
  final int overByMinorUnits;

  bool get isOverAllowance => overByMinorUnits > 0;
}

abstract final class QuickAddPreviewCalculator {
  /// The Safe-to-Spend result must already include the hypothetical expense.
  /// A null result means no spending budget is configured.
  static QuickAddPreview? fromSafeToSpend(SafeToSpendResult result) {
    if (result.status == SafeToSpendStatus.noBudget ||
        result.spendablePool <= 0) {
      return null;
    }
    final left = result.safeToSpendToday;
    return QuickAddPreview(
      leftMinorUnits: left > 0 ? left : 0,
      overByMinorUnits: left < 0 ? -left : 0,
    );
  }
}
