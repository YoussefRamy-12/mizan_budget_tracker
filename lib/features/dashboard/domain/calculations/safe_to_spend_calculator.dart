import '../../../../core/money/money_units.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

enum SafeToSpendStatus {
  available,
  exhausted,
  overspent,
  noBudget,
  pastMonth,
  futureMonth,
}

class SafeToSpendResult {
  const SafeToSpendResult({
    required this.status,
    this.amountMinorUnits,
    this.remainingDays,
    this.spentMinorUnits = 0,
    this.budgetMinorUnits = 0,
  });

  final SafeToSpendStatus status;
  final int? amountMinorUnits;
  final int? remainingDays;
  final int spentMinorUnits;
  final int budgetMinorUnits;

  bool get hasAmount => amountMinorUnits != null;

  String get label => switch (status) {
        SafeToSpendStatus.available => AppStrings.safeToSpendToday,
        SafeToSpendStatus.exhausted => AppStrings.spendingBudgetFullyUsed,
        SafeToSpendStatus.overspent => AppStrings.spendingBudgetExceeded,
        SafeToSpendStatus.noBudget => AppStrings.setSpendingBudget,
        SafeToSpendStatus.pastMonth => AppStrings.viewingPastMonth,
        SafeToSpendStatus.futureMonth => AppStrings.viewingFutureMonth,
      };
}

/// Presentation-only daily spending guidance.
///
/// Does not modify or replace any existing budget calculator. The plan input
/// uses the persisted v3 shape: buckets with type and categoryIds. When no
/// plan exists (migrated profiles), all categories with monthly limits apply.
abstract final class SafeToSpendCalculator {
  static SafeToSpendResult calculate({
    required List<BudgetCategory> categories,
    required List<MoneyTransaction> transactions,
    required Map<String, dynamic>? plan,
    required DateTime selectedMonth,
    required DateTime today,
  }) {
    final month = DateTime(selectedMonth.year, selectedMonth.month);
    final currentMonth = DateTime(today.year, today.month);

    if (month.isBefore(currentMonth)) {
      return const SafeToSpendResult(status: SafeToSpendStatus.pastMonth);
    }
    if (month.isAfter(currentMonth)) {
      return const SafeToSpendResult(status: SafeToSpendStatus.futureMonth);
    }

    // Migrated profiles predate budget plans. In that case, every category
    // with a monthly limit contributes to the spending guide.
    final spendingCategoryIds = <String>{};
    if (plan == null) {
      spendingCategoryIds.addAll(
        categories
            .where((category) => category.monthlyLimitMinorUnits > 0)
            .map((category) => category.id),
      );
    } else {
      final buckets = plan['buckets'];
      if (buckets is! List || buckets.isEmpty) {
        return const SafeToSpendResult(status: SafeToSpendStatus.noBudget);
      }
      for (final item in buckets) {
        if (item is! Map) continue;
        final bucket = Map<String, dynamic>.from(item);
        if (bucket['type'] != 'spending') continue;
        final ids = bucket['categoryIds'];
        if (ids is List) {
          spendingCategoryIds.addAll(ids.whereType<String>());
        }
      }
    }

    if (spendingCategoryIds.isEmpty) {
      return const SafeToSpendResult(status: SafeToSpendStatus.noBudget);
    }

    final budget = categories
        .where((category) => spendingCategoryIds.contains(category.id))
        .fold<BigInt>(
          BigInt.zero,
          (sum, category) => sum + BigInt.from(category.monthlyLimitMinorUnits),
        );

    if (budget <= BigInt.zero) {
      return const SafeToSpendResult(status: SafeToSpendStatus.noBudget);
    }

    final spent = transactions
        .where((transaction) =>
            transaction.type == TxType.expense &&
            spendingCategoryIds.contains(transaction.categoryId) &&
            transaction.date.year == month.year &&
            transaction.date.month == month.month)
        .fold<BigInt>(
          BigInt.zero,
          (sum, transaction) => sum + BigInt.from(transaction.amountMinorUnits),
        );

    final budgetValue = _safeInt(budget);
    final spentValue = _safeInt(spent);

    if (spent > budget) {
      return SafeToSpendResult(
        status: SafeToSpendStatus.overspent,
        spentMinorUnits: spentValue,
        budgetMinorUnits: budgetValue,
      );
    }

    final remaining = budget - spent;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Today is included, so even the last day has one remaining day.
    final remainingDays =
        (daysInMonth - today.day + 1).clamp(1, daysInMonth).toInt();
    final daily = remaining ~/ BigInt.from(remainingDays);

    return SafeToSpendResult(
      status: remaining == BigInt.zero
          ? SafeToSpendStatus.exhausted
          : SafeToSpendStatus.available,
      amountMinorUnits: _safeInt(daily),
      remainingDays: remainingDays,
      spentMinorUnits: spentValue,
      budgetMinorUnits: budgetValue,
    );
  }

  static int _safeInt(BigInt value) {
    final maximum = BigInt.from(MoneyUnits.maximumSafeMinorUnits);
    if (value > maximum) return MoneyUnits.maximumSafeMinorUnits;
    if (value < -maximum) return -MoneyUnits.maximumSafeMinorUnits;
    return value.toInt();
  }
}
