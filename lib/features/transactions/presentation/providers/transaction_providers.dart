import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../data/repositories/transaction_repository_impl.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/entities/tx_type.dart';
import '../../domain/repositories/transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  final storage = ref.watch(budgetStorageDataSourceProvider);
  return TransactionRepositoryImpl(storage);
});

final selectedMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

final transactionFilterProvider = StateProvider<String>((ref) => 'All');

class TransactionListNotifier extends AsyncNotifier<List<MoneyTransaction>> {
  @override
  Future<List<MoneyTransaction>> build() async {
    final repo = ref.watch(transactionRepositoryProvider);
    return repo.getTransactions();
  }

  Future<bool> addTransaction({
    required TxType type,
    required String? categoryId,
    required double amount,
    required String title,
    String note = '',
    DateTime? date,
  }) async {
    final repo = ref.read(transactionRepositoryProvider);
    final resolvedTitle = title.trim().isEmpty
        ? (type == TxType.income ? 'Income' : 'Expense')
        : title.trim();

    final tx = MoneyTransaction(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: resolvedTitle,
      categoryId: type == TxType.income ? 'income' : (categoryId ?? 'other'),
      amount: amount,
      type: type,
      date: date ?? DateTime.now(),
      note: note.trim(),
    );

    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await repo.addTransaction(tx);
      return repo.getTransactions();
    });
    state = result;
    if (result.hasError) {
      throw result.error!;
    }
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
    if (result.hasError) {
      throw result.error!;
    }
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
    if (result.hasError) {
      throw result.error!;
    }
    return true;
  }
}

final transactionListNotifierProvider =
    AsyncNotifierProvider<TransactionListNotifier, List<MoneyTransaction>>(
  TransactionListNotifier.new,
);

final monthTransactionsProvider = Provider<List<MoneyTransaction>>((ref) {
  final transactionsAsync = ref.watch(transactionListNotifierProvider);
  final transactions = transactionsAsync.valueOrNull ?? [];
  final month = ref.watch(selectedMonthProvider);

  return transactions.where((t) {
    return t.date.year == month.year && t.date.month == month.month;
  }).toList();
});

final filteredTransactionsProvider = Provider<List<MoneyTransaction>>((ref) {
  final transactionsAsync = ref.watch(transactionListNotifierProvider);
  final transactions = transactionsAsync.valueOrNull ?? [];
  final filter = ref.watch(transactionFilterProvider);

  final filtered = transactions.where((t) {
    if (filter == 'Income') return t.type == TxType.income;
    if (filter == 'Expenses') return t.type == TxType.expense;
    return true;
  }).toList();

  filtered.sort((a, b) => b.date.compareTo(a.date));
  return filtered;
});
