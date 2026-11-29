import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/repositories/transaction_repository.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  TransactionRepositoryImpl(this._storageDataSource);

  final BudgetStorageDataSource _storageDataSource;

  @override
  Future<List<MoneyTransaction>> getTransactions() async {
    final state = await _storageDataSource.loadState();
    return state.transactions;
  }

  @override
  Future<void> addTransaction(MoneyTransaction transaction) async {
    // Always reload the backing store before reading and merging state.
    final state = await _storageDataSource.loadState();
    final updatedTransactions = [transaction, ...state.transactions];
    await _storageDataSource.saveState(
      state.copyWith(transactions: updatedTransactions),
    );
  }

  @override
  Future<void> updateTransaction(MoneyTransaction transaction) async {
    // Always reload the backing store before reading and merging state.
    final state = await _storageDataSource.loadState();
    final updatedTransactions = state.transactions.map((t) {
      return t.id == transaction.id ? transaction : t;
    }).toList();
    await _storageDataSource.saveState(
      state.copyWith(transactions: updatedTransactions),
    );
  }

  @override
  Future<void> deleteTransaction(String id) async {
    // Always reload the backing store before reading and merging state.
    final state = await _storageDataSource.loadState();
    final updatedTransactions =
        state.transactions.where((t) => t.id != id).toList();
    await _storageDataSource.saveState(
      state.copyWith(transactions: updatedTransactions),
    );
  }
}
