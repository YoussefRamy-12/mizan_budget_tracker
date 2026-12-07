import '../entities/goal.dart';
import '../../../transactions/domain/entities/money_transaction.dart';

abstract interface class GoalRepository {
  Future<List<Goal>> getGoals();

  Future<Goal> createGoal({
    required String id,
    required String name,
    required int targetPiastres,
    required DateTime createdAt,
    DateTime? targetDate,
    String? categoryId,
  });

  Future<void> updateGoal(Goal goal);
  Future<void> deleteGoal(String id);
  Future<void> setArchived(String id, bool isArchived);

  Future<MoneyTransaction> addContribution({
    required String goalId,
    required int amountPiastres,
    required DateTime date,
    String note = '',
    String? transactionId,
  });
}
