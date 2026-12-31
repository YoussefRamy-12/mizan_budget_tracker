import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../data/repositories/recurring_repository_impl.dart';
import '../../domain/entities/recurring_rule.dart';
import '../../domain/repositories/recurring_repository.dart';

final recurringClockProvider = safeToSpendClockProvider;

final recurringRepositoryProvider =
    Provider<RecurringRepository>((ref) => RecurringRepositoryImpl(
          ref.watch(budgetStorageDataSourceProvider),
          clock: ref.watch(recurringClockProvider),
        ));

class RecurringRulesNotifier extends AsyncNotifier<List<RecurringRule>> {
  @override
  Future<List<RecurringRule>> build() async {
    ref.listen(storageChangesProvider, (previous, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    final repository = ref.watch(recurringRepositoryProvider);
    await repository.processDue(today: ref.read(recurringClockProvider)());
    // Catch-up may post transactions as well as advance recurring rules.
    notifyLocalRecurringRulesChanged(ref);
    notifyLocalTransactionChanged(ref);
    return repository.getRules();
  }

  Future<void> runCatchUp() async {
    final repository = ref.read(recurringRepositoryProvider);
    await repository.processDue(today: ref.read(recurringClockProvider)());
    ref.invalidate(transactionListNotifierProvider);
    notifyLocalRecurringRulesChanged(ref);
    notifyLocalTransactionChanged(ref);
    state = AsyncData(await repository.getRules());
  }

  Future<void> save(RecurringRule rule) async {
    final repository = ref.read(recurringRepositoryProvider);
    await repository.saveRule(rule);
    await repository.processDue(today: ref.read(recurringClockProvider)());
    ref.invalidate(transactionListNotifierProvider);
    notifyLocalRecurringRulesChanged(ref);
    notifyLocalTransactionChanged(ref);
    state = AsyncData(await repository.getRules());
  }

  Future<void> setPaused(String id, bool paused) async {
    final repository = ref.read(recurringRepositoryProvider);
    final today = ref.read(recurringClockProvider)();
    await repository.setPaused(id, paused, today: today);
    if (!paused) {
      await repository.processDue(today: today);
      ref.invalidate(transactionListNotifierProvider);
      notifyLocalTransactionChanged(ref);
    }
    notifyLocalRecurringRulesChanged(ref);
    state = AsyncData(await repository.getRules());
  }

  Future<void> delete(
    String id, {
    bool deletePostedTransactions = false,
  }) async {
    final repository = ref.read(recurringRepositoryProvider);
    await repository.deleteRule(
      id,
      deletePostedTransactions: deletePostedTransactions,
    );
    if (deletePostedTransactions) {
      ref.invalidate(transactionListNotifierProvider);
      notifyLocalTransactionChanged(ref);
    }
    notifyLocalRecurringRulesChanged(ref);
    state = AsyncData(await repository.getRules());
  }
}

final recurringRulesProvider =
    AsyncNotifierProvider<RecurringRulesNotifier, List<RecurringRule>>(
  RecurringRulesNotifier.new,
);
