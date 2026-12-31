import '../../../../core/money/money_units.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import '../../domain/entities/goal.dart';
import '../../domain/repositories/goal_repository.dart';

class GoalRepositoryImpl implements GoalRepository {
  GoalRepositoryImpl(
    this._storage, {
    void Function()? onGoalsChanged,
    void Function()? onTransactionsChanged,
  })  : _onGoalsChanged = onGoalsChanged,
        _onTransactionsChanged = onTransactionsChanged;

  final BudgetStorageDataSource _storage;
  final void Function()? _onGoalsChanged;
  final void Function()? _onTransactionsChanged;

  List<String> _savingCategoryIds(BudgetStoredState state) {
    final plan = state.settings['plan'];
    if (plan is! Map || plan['buckets'] is! List) return const [];
    final available = state.categories.map((category) => category.id).toSet();
    final ids = <String>[];
    for (final bucket in plan['buckets'] as List) {
      if (bucket is Map &&
          bucket['type'] == 'saving' &&
          bucket['categoryIds'] is List) {
        for (final id in bucket['categoryIds'] as List) {
          if (id is String && available.contains(id) && !ids.contains(id)) {
            ids.add(id);
          }
        }
      }
    }
    return ids;
  }

  String? _resolveCategory(Goal goal, BudgetStoredState state) {
    final savingIds = _savingCategoryIds(state);
    if (savingIds.contains(goal.categoryId)) return goal.categoryId;
    return savingIds.isEmpty ? null : savingIds.first;
  }

  @override
  Future<List<Goal>> getGoals() async {
    final state = await _storage.loadState();
    return state.goals.map((goal) {
      final resolved = _resolveCategory(goal, state);
      return resolved == null || resolved == goal.categoryId
          ? goal
          : goal.copyWith(categoryId: resolved);
    }).toList();
  }

  @override
  Future<Goal> createGoal({
    required String id,
    required String name,
    required int targetPiastres,
    required DateTime createdAt,
    DateTime? targetDate,
    String? categoryId,
  }) async {
    final state = await _storage.loadState();
    final savingIds = _savingCategoryIds(state);
    final resolvedCategoryId =
        categoryId ?? (savingIds.isEmpty ? null : savingIds.first);
    if (resolvedCategoryId == null || !savingIds.contains(resolvedCategoryId)) {
      throw StateError(
          'No available saving category can receive goal contributions.');
    }
    final goal = Goal(
      id: id,
      name: name.trim(),
      targetPiastres: targetPiastres,
      targetDate: targetDate == null ? null : dateOnly(targetDate),
      categoryId: resolvedCategoryId,
      createdAt: dateOnly(createdAt),
    );
    goal.validate();
    if (state.goals.any((existing) => existing.id == id)) {
      throw ArgumentError('Goal $id already exists.');
    }
    await _storage.saveState(state.copyWith(goals: [...state.goals, goal]));
    _onGoalsChanged?.call();
    return goal;
  }

  @override
  Future<void> updateGoal(Goal goal) async {
    goal.validate();
    final state = await _storage.loadState();
    final index = state.goals.indexWhere((item) => item.id == goal.id);
    if (index < 0) throw ArgumentError('Goal ${goal.id} not found.');
    final resolved = _resolveCategory(goal, state);
    final updated = goal.copyWith(
      name: goal.name.trim(),
      categoryId: resolved ?? goal.categoryId,
    );
    final goals = [...state.goals]..[index] = updated;
    await _storage.saveState(state.copyWith(goals: goals));
    _onGoalsChanged?.call();
  }

  @override
  Future<void> deleteGoal(String id) async {
    final state = await _storage.loadState();
    if (!state.goals.any((goal) => goal.id == id)) {
      throw ArgumentError('Goal $id not found.');
    }
    final transactions = state.transactions
        .map((tx) => tx.goalId == id ? tx.copyWith(clearGoalId: true) : tx)
        .toList();
    await _storage.saveState(state.copyWith(
      goals: state.goals.where((goal) => goal.id != id).toList(),
      transactions: transactions,
    ));
    _onGoalsChanged?.call();
    _onTransactionsChanged?.call();
  }

  @override
  Future<void> setArchived(String id, bool isArchived) async {
    final state = await _storage.loadState();
    final index = state.goals.indexWhere((goal) => goal.id == id);
    if (index < 0) throw ArgumentError('Goal $id not found.');
    final goals = [...state.goals]..[index] =
        state.goals[index].copyWith(isArchived: isArchived);
    await _storage.saveState(state.copyWith(goals: goals));
    _onGoalsChanged?.call();
  }

  @override
  Future<MoneyTransaction> addContribution({
    required String goalId,
    required int amountPiastres,
    required DateTime date,
    String note = '',
    String? transactionId,
  }) async {
    if (amountPiastres <= 0 ||
        amountPiastres > MoneyUnits.maximumSafeMinorUnits) {
      throw ArgumentError.value(amountPiastres, 'amountPiastres');
    }
    final state = await _storage.loadState();
    final goal = state.goals.firstWhere(
      (item) => item.id == goalId,
      orElse: () => throw ArgumentError('Goal $goalId not found.'),
    );
    final categoryId = _resolveCategory(goal, state);
    if (categoryId == null) {
      throw StateError(
          'This goal has no available saving category for new contributions.');
    }
    final id = transactionId ?? date.microsecondsSinceEpoch.toString();
    if (state.transactions.any((tx) => tx.id == id)) {
      throw ArgumentError('Transaction $id already exists.');
    }
    final transaction = MoneyTransaction.minorUnits(
      id: id,
      title: goal.name,
      categoryId: categoryId,
      amountMinorUnits: amountPiastres,
      type: TxType.expense,
      date: date,
      note: note.trim().isEmpty ? goal.name : note.trim(),
      goalId: goalId,
    );
    await _storage.saveState(
      state.copyWith(transactions: [transaction, ...state.transactions]),
    );
    _onTransactionsChanged?.call();
    return transaction;
  }
}
