import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

abstract final class BudgetCalculator {
  static int calculateTotalBudgetMinorUnits(List<BudgetCategory> categories) =>
      categories.fold<int>(0, (sum, c) => sum + c.monthlyLimitMinorUnits);
  static int calculateTotalExpensesMinorUnits(
          List<MoneyTransaction> transactions) =>
      transactions
          .where((t) => t.type == TxType.expense)
          .fold<int>(0, (sum, t) => sum + t.amountMinorUnits);
  static int calculateTotalIncomeMinorUnits(
          List<MoneyTransaction> transactions) =>
      transactions
          .where((t) => t.type == TxType.income)
          .fold<int>(0, (sum, t) => sum + t.amountMinorUnits);
  static double calculateTotalBudget(List<BudgetCategory> categories) =>
      calculateTotalBudgetMinorUnits(categories) / 100;
  static double calculateTotalExpenses(List<MoneyTransaction> transactions) =>
      calculateTotalExpensesMinorUnits(transactions) / 100;
  static double calculateTotalIncome(List<MoneyTransaction> transactions) =>
      calculateTotalIncomeMinorUnits(transactions) / 100;
  static double calculateRemaining(double budgetTotal, double expenses) =>
      budgetTotal - expenses;
  static double calculateSpentPercentage(double budgetTotal, double expenses) =>
      budgetTotal <= 0 ? 0.0 : (expenses / budgetTotal).clamp(0.0, 1.0);
  static int calculateCategoryExpensesMinorUnits(
          List<MoneyTransaction> transactions, String categoryId) =>
      transactions
          .where((t) => t.type == TxType.expense && t.categoryId == categoryId)
          .fold<int>(0, (sum, t) => sum + t.amountMinorUnits);
  static double calculateCategoryExpenses(
          List<MoneyTransaction> transactions, String categoryId) =>
      calculateCategoryExpensesMinorUnits(transactions, categoryId) / 100;
  static double calculateCategorySpentPercentage(
          double monthlyLimit, double used) =>
      monthlyLimit <= 0 ? 0.0 : (used / monthlyLimit).clamp(0.0, 1.0);
  static bool isCategoryOverBudget(double monthlyLimit, double used) =>
      monthlyLimit > 0 && used > monthlyLimit;
}
