import '../entities/money_transaction.dart';

abstract class TransactionRepository {
  Future<List<MoneyTransaction>> getTransactions();
  Future<void> addTransaction(MoneyTransaction transaction);
  Future<void> updateTransaction(MoneyTransaction transaction);
  Future<void> deleteTransaction(String id);
}
