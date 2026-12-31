import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../data/repositories/transaction_repository_impl.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/entities/tx_type.dart';
import '../../domain/repositories/transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) =>
    TransactionRepositoryImpl(ref.watch(budgetStorageDataSourceProvider)));
final selectedMonthProvider = StateProvider<DateTime>((ref) {
  final now = ref.watch(safeToSpendClockProvider)();
  return DateTime(now.year, now.month);
});
final transactionFilterProvider = StateProvider<String>((ref) => 'All');

class TransactionListNotifier extends AsyncNotifier<List<MoneyTransaction>> {
  @override
  Future<List<MoneyTransaction>> build() async {
    ref.listen(storageChangesProvider, (previous, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    return ref.watch(transactionRepositoryProvider).getTransactions();
  }

  Future<bool> addTransaction(
      {required TxType type,
      required String? categoryId,
      required int amountMinorUnits,
      required String title,
      String note = '',
      DateTime? date,
      String? id}) async {
    final repo = ref.read(transactionRepositoryProvider);
    final resolvedTitle = title.trim().isEmpty
        ? (type == TxType.income ? 'Income' : 'Expense')
        : title.trim();
    final tx = MoneyTransaction.minorUnits(
        id: id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: resolvedTitle,
        categoryId: type == TxType.income ? 'income' : (categoryId ?? 'other'),
        amountMinorUnits: amountMinorUnits,
        type: type,
        date: date ?? DateTime.now(),
        note: note.trim());
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await repo.addTransaction(tx);
      return repo.getTransactions();
    });
    state = result;
    if (result.hasError) throw result.error!;
    notifyLocalTransactionChanged(ref);
    return true;
  }

  Future<bool> updateTransaction(MoneyTransaction transaction) async {
    final repo = ref.read(transactionRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await repo.updateTransaction(transaction);
      return repo.getTransactions();
    });
    state = result;
    if (result.hasError) throw result.error!;
    notifyLocalTransactionChanged(ref);
    return true;
  }

  Future<bool> deleteTransaction(String id) async {
    final repo = ref.read(transactionRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await repo.deleteTransaction(id);
      return repo.getTransactions();
    });
    state = result;
    if (result.hasError) throw result.error!;
    notifyLocalTransactionChanged(ref);
    return true;
  }

  Future<bool> restoreTransaction(MoneyTransaction transaction) async {
    final repo = ref.read(transactionRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      // Reuse the normal add path: the repository reloads the latest state
      // before writing, so intervening writes from another tab are preserved.
      await repo.addTransaction(transaction);
      return repo.getTransactions();
    });
    state = result;
    if (result.hasError) throw result.error!;
    notifyLocalTransactionChanged(ref);
    return true;
  }
}

final transactionListNotifierProvider =
    AsyncNotifierProvider<TransactionListNotifier, List<MoneyTransaction>>(
        TransactionListNotifier.new);
final monthTransactionsProvider = Provider<List<MoneyTransaction>>((ref) {
  final transactions =
      ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
  final month = ref.watch(selectedMonthProvider);
  return transactions
      .where((t) => t.date.year == month.year && t.date.month == month.month)
      .toList();
});
final filteredTransactionsProvider = Provider<List<MoneyTransaction>>((ref) {
  final transactions =
      ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
  final filter = ref.watch(transactionFilterProvider);
  final filtered = transactions.where((t) {
    if (filter == 'Income') return t.type == TxType.income;
    if (filter == 'Expenses') return t.type == TxType.expense;
    return true;
  }).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  return filtered;
});
