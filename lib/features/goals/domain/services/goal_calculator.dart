import '../entities/goal.dart';
import '../../../transactions/domain/entities/money_transaction.dart';

enum GoalStatus { completed, onTrack, behind, overdue, noDate }

class GoalProgress {
  const GoalProgress({
    required this.goal,
    required this.savedPiastres,
    required this.remainingPiastres,
    required this.progressFraction,
    required this.isCompleted,
    required this.contributedThisMonth,
    required this.status,
    required this.resolvedCategoryId,
    required this.canReceiveContributions,
    this.monthsLeft,
    this.suggestedMonthlyPiastres,
  });

  final Goal goal;
  final int savedPiastres;
  final int remainingPiastres;
  final double progressFraction;
  final bool isCompleted;
  final int contributedThisMonth;
  final GoalStatus status;
  final int? monthsLeft;
  final int? suggestedMonthlyPiastres;
  final String? resolvedCategoryId;
  final bool canReceiveContributions;
}

abstract final class GoalCalculator {
  static GoalProgress calculate({
    required Goal goal,
    required List<MoneyTransaction> transactions,
    required DateTime now,
    String? resolvedCategoryId,
  }) {
    final linked = transactions.where((tx) => tx.goalId == goal.id);
    final saved = linked.fold<int>(
      0,
      (sum, tx) => sum + tx.amountMinorUnits,
    );
    final today = dateOnly(now);
    final thisMonth = linked
        .where((tx) =>
            tx.date.year == today.year && tx.date.month == today.month)
        .fold<int>(0, (sum, tx) => sum + tx.amountMinorUnits);
    final remaining = saved >= goal.targetPiastres
        ? 0
        : goal.targetPiastres - saved;
    final completed = saved >= goal.targetPiastres;
    final fraction =
        (saved / goal.targetPiastres).clamp(0.0, 1.0).toDouble();

    final target = goal.targetDate;
    int? monthsLeft;
    int? suggested;
    if (target != null) {
      monthsLeft = (target.year - today.year) * 12 +
          target.month -
          today.month +
          1;
      if (!target.isBefore(today) && monthsLeft < 1) monthsLeft = 1;
      if (monthsLeft > 0) {
        suggested = remaining ~/ monthsLeft;
        if (remaining % monthsLeft != 0) suggested++;
      }
    }

    GoalStatus status;
    if (completed) {
      status = GoalStatus.completed;
    } else if (target == null) {
      status = GoalStatus.noDate;
    } else if (target.isBefore(today)) {
      status = GoalStatus.overdue;
    } else {
      final totalDays = target.difference(goal.createdAt).inDays + 1;
      final elapsedDays = today.difference(goal.createdAt).inDays + 1;
      final boundedElapsed = elapsedDays.clamp(0, totalDays).toInt();
      final expected = totalDays <= 0
          ? goal.targetPiastres
          : ((BigInt.from(goal.targetPiastres) * BigInt.from(boundedElapsed) +
                      BigInt.from(totalDays - 1)) ~/
                  BigInt.from(totalDays))
              .toInt();
      status = saved >= expected ||
              (suggested != null && thisMonth >= suggested)
          ? GoalStatus.onTrack
          : GoalStatus.behind;
    }

    return GoalProgress(
      goal: goal,
      savedPiastres: saved,
      remainingPiastres: remaining,
      progressFraction: fraction,
      isCompleted: completed,
      contributedThisMonth: thisMonth,
      status: status,
      monthsLeft: monthsLeft,
      suggestedMonthlyPiastres: suggested,
      resolvedCategoryId: resolvedCategoryId,
      canReceiveContributions: resolvedCategoryId != null,
    );
  }
}
