import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

abstract final class BudgetCalculator {
  static double calculateTotalBudget(List<BudgetCategory> categories) {
    return categories.fold<double>(0.0, (acc, c) => acc + c.monthlyLimit);
  }

  static double calculateTotalExpenses(List<MoneyTransaction> transactions) {
    return transactions
        .where((t) => t.type == TxType.expense)
        .fold<double>(0.0, (acc, t) => acc + t.amount);
  }

  static double calculateTotalIncome(List<MoneyTransaction> transactions) {
    return transactions
        .where((t) => t.type == TxType.income)
        .fold<double>(0.0, (acc, t) => acc + t.amount);
  }

  static double calculateRemaining(double budgetTotal, double expenses) {
    return budgetTotal - expenses;
  }

  static double calculateSpentPercentage(double budgetTotal, double expenses) {
    if (budgetTotal <= 0) return 0.0;
    return (expenses / budgetTotal).clamp(0.0, 1.0);
  }

  static double calculateCategoryExpenses(
    List<MoneyTransaction> transactions,
    String categoryId,
  ) {
    return transactions
        .where((t) => t.type == TxType.expense && t.categoryId == categoryId)
        .fold<double>(0.0, (acc, t) => acc + t.amount);
  }

  static double calculateCategorySpentPercentage(
    double monthlyLimit,
    double used,
  ) {
    if (monthlyLimit <= 0) return 0.0;
    return (used / monthlyLimit).clamp(0.0, 1.0);
  }

  static bool isCategoryOverBudget(double monthlyLimit, double used) {
    return monthlyLimit > 0 && used > monthlyLimit;
  }
}
