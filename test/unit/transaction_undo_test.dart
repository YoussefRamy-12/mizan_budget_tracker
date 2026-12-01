import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/repositories/transaction_repository.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

final originalTransaction = MoneyTransaction.minorUnits(
  id: 'tx-original',
  title: 'Coffee',
  categoryId: 'food',
  amountMinorUnits: 8500,
  type: TxType.expense,
  date: DateTime(2026, 12, 1),
  note: 'Oat milk',
);

class InMemoryTransactionRepository implements TransactionRepository {
  InMemoryTransactionRepository([List<MoneyTransaction>? initial])
      : transactions = List.of(initial ?? const <MoneyTransaction>[]);

  List<MoneyTransaction> transactions;

  @override
  Future<List<MoneyTransaction>> getTransactions() async =>
      List.unmodifiable(transactions);

  @override
  Future<void> addTransaction(MoneyTransaction transaction) async {
    transactions = [
      transaction,
      ...transactions.where((item) => item.id != transaction.id),
    ];
  }

  @override
  Future<void> updateTransaction(MoneyTransaction transaction) async {
    transactions = transactions
        .map((item) => item.id == transaction.id ? transaction : item)
        .toList();
  }

  @override
  Future<void> deleteTransaction(String id) async {
    transactions = transactions.where((item) => item.id != id).toList();
  }
}

ProviderContainer createContainer(
  InMemoryTransactionRepository repository, {
  Stream<int>? storageChanges,
}) {
  return ProviderContainer(
    overrides: [
      transactionRepositoryProvider.overrideWithValue(repository),
      if (storageChanges != null)
        storageChangesProvider.overrideWith((ref) => storageChanges),
    ],
  );
}

void main() {
  test('undo restores the exact original transaction', () async {
    final repository =
        InMemoryTransactionRepository([originalTransaction]);
    final container = createContainer(repository);
    addTearDown(container.dispose);

    await container.read(transactionListNotifierProvider.future);
    final notifier = container.read(transactionListNotifierProvider.notifier);

    await notifier.deleteTransaction(originalTransaction.id);
    expect(
      (await container.read(transactionListNotifierProvider.future)),
      isEmpty,
    );

    await notifier.restoreTransaction(originalTransaction);
    final restored =
        await container.read(transactionListNotifierProvider.future);

    expect(restored, hasLength(1));
    expect(restored.single, originalTransaction);
  });

  test('undo after another write preserves both transactions', () async {
    final repository =
        InMemoryTransactionRepository([originalTransaction]);
    final container = createContainer(repository);
    addTearDown(container.dispose);

    await container.read(transactionListNotifierProvider.future);
    final notifier = container.read(transactionListNotifierProvider.notifier);

    await notifier.deleteTransaction(originalTransaction.id);
    await notifier.addTransaction(
      type: TxType.expense,
      categoryId: 'food',
      amountMinorUnits: 12500,
      title: 'Lunch after delete',
      note: 'Intervening write',
      date: DateTime(2026, 12, 2),
    );
    await notifier.restoreTransaction(originalTransaction);

    final rows = await container.read(transactionListNotifierProvider.future);
    expect(rows, hasLength(2));
    expect(rows, contains(originalTransaction));
    expect(rows.any((item) => item.title == 'Lunch after delete'), isTrue);
  });

  test('another tab observes delete and re-add through storage changes',
      () async {
    final repository =
        InMemoryTransactionRepository([originalTransaction]);
    final changes = StreamController<int>.broadcast();
    final firstTab = createContainer(repository, storageChanges: changes.stream);
    final secondTab = createContainer(repository, storageChanges: changes.stream);
    final secondTabSubscription = secondTab.listen(
      transactionListNotifierProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      secondTabSubscription.close();
      firstTab.dispose();
      secondTab.dispose();
      await changes.close();
    });

    await firstTab.read(transactionListNotifierProvider.future);
    await secondTab.read(transactionListNotifierProvider.future);

    await firstTab
        .read(transactionListNotifierProvider.notifier)
        .deleteTransaction(originalTransaction.id);
    changes.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final afterDelete =
        await secondTab.read(transactionListNotifierProvider.future);
    expect(afterDelete, isEmpty);

    await firstTab
        .read(transactionListNotifierProvider.notifier)
        .restoreTransaction(originalTransaction);
    changes.add(2);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final afterUndo =
        await secondTab.read(transactionListNotifierProvider.future);
    expect(afterUndo, [originalTransaction]);
  });
}
