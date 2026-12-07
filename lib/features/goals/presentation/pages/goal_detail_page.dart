import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../onboarding/presentation/dialogs/budget_plan_management_dialog.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/services/goal_calculator.dart';
import '../providers/goal_providers.dart';
import '../sheets/goal_contribution_sheet.dart';
import 'goal_form_page.dart';

class GoalDetailPage extends ConsumerWidget {
  const GoalDetailPage({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(allGoalProgressProvider);
    final transactionsAsync = ref.watch(transactionListNotifierProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.goalDetailTitle)),
      body: goalsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text(AppStrings.goalLoadFailed)),
        data: (goals) {
          final matches = goals.where((item) => item.goal.id == goalId);
          if (matches.isEmpty) {
            return const Center(child: Text(AppStrings.goalNotFound));
          }
          final progress = matches.first;
          final linked = (transactionsAsync.valueOrNull ??
                  const <MoneyTransaction>[])
              .where((tx) => tx.goalId == goalId)
              .toList()
            ..sort((a, b) {
              final date = b.date.compareTo(a.date);
              return date != 0 ? date : b.id.compareTo(a.id);
            });
          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppDesignTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProgressCard(progress: progress),
                const SizedBox(height: AppDesignTokens.space3),
                _MetricsCard(progress: progress),
                const SizedBox(height: AppDesignTokens.space4),
                if (!progress.canReceiveContributions)
                  _NoSavingCategoryCard(
                    onOpenPlan: () =>
                        BudgetPlanManagementDialog.show(context, ref),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => _addContribution(context, ref, progress),
                    icon: const Icon(Icons.add),
                    label: const Text(AppStrings.goalAddContributionAction),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                const SizedBox(height: AppDesignTokens.space2),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppDesignTokens.space2,
                  runSpacing: AppDesignTokens.space2,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => GoalFormPage(goal: progress.goal),
                          ),
                        );
                        ref.invalidate(allGoalProgressProvider);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text(AppStrings.goalEditAction),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _toggleArchive(context, ref,
                          progress.goal.id, !progress.goal.isArchived),
                      icon: Icon(progress.goal.isArchived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined),
                      label: Text(progress.goal.isArchived
                          ? AppStrings.goalUnarchiveAction
                          : AppStrings.goalArchiveAction),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48)),
                    ),
                    TextButton.icon(
                      onPressed: () => _deleteGoal(context, ref),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text(AppStrings.goalDeleteAction),
                      style:
                          TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignTokens.space5),
                Text(AppStrings.goalContributionsTitle,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppDesignTokens.space2),
                if (transactionsAsync.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (linked.isEmpty)
                  GlassCard(
                    dark: Theme.of(context).brightness == Brightness.dark,
                    padding: const EdgeInsets.all(AppDesignTokens.space4),
                    child: const Text(AppStrings.goalNoContributions,
                        textAlign: TextAlign.center),
                  )
                else
                  ...linked.map((transaction) => Padding(
                        padding: const EdgeInsets.only(
                            bottom: AppDesignTokens.space2),
                        child: GlassCard(
                          dark: Theme.of(context).brightness == Brightness.dark,
                          padding: const EdgeInsets.all(AppDesignTokens.space3),
                          child: Row(
                            children: [
                              const Icon(Icons.savings_outlined),
                              const SizedBox(width: AppDesignTokens.space2),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        transaction.note.isEmpty
                                            ? transaction.title
                                            : transaction.note,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    Text(
                                        DateFormat.yMMMd()
                                            .format(transaction.date),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            )),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppDesignTokens.space2),
                              Text(
                                  CurrencyFormatters.formatMinorUnits(
                                      transaction.amountMinorUnits),
                                  style:
                                      Theme.of(context).textTheme.titleSmall),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _addContribution(
    BuildContext context,
    WidgetRef ref,
    GoalProgress progress,
  ) async {
    final transaction = await GoalContributionSheet.show(context, progress);
    if (transaction == null || !context.mounted) return;
    ref.invalidate(allGoalProgressProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.goalContributionSaved(
          CurrencyFormatters.formatMinorUnits(transaction.amountMinorUnits),
        )),
        duration: const Duration(seconds: 5),
        persist: false,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: AppStrings.quickAddUndo,
          onPressed: () async {
            try {
              await ref
                  .read(transactionListNotifierProvider.notifier)
                  .deleteTransaction(transaction.id);
              ref.invalidate(allGoalProgressProvider);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(AppStrings.goalUndoFailed)),
                );
              }
            }
          },
        ),
      ),
    );
  }

  Future<void> _toggleArchive(
    BuildContext context,
    WidgetRef ref,
    String id,
    bool archive,
  ) async {
    try {
      await ref.read(goalRepositoryProvider).setArchived(id, archive);
      ref.invalidate(allGoalProgressProvider);
      if (context.mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.goalSaveFailed)),
        );
      }
    }
  }

  Future<void> _deleteGoal(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.goalDeleteConfirmTitle),
        content: const Text(AppStrings.goalDeleteConfirmDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStrings.csvCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStrings.goalDeleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(goalRepositoryProvider).deleteGoal(goalId);
      ref.invalidate(allGoalProgressProvider);
      ref.invalidate(transactionListNotifierProvider);
      if (context.mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.goalSaveFailed)),
        );
      }
    }
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = _status(progress.status);
    return GlassCard(
      dark: Theme.of(context).brightness == Brightness.dark,
      padding: const EdgeInsets.all(AppDesignTokens.space5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(progress.goal.name,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppDesignTokens.space2),
          Row(
            children: [
              Icon(status.$2, color: colors.onSurfaceVariant),
              const SizedBox(width: AppDesignTokens.space1),
              Expanded(
                  child: Text(status.$1,
                      style: Theme.of(context).textTheme.labelLarge)),
              if (progress.isCompleted)
                Text(AppStrings.goalReached,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        )),
            ],
          ),
          const SizedBox(height: AppDesignTokens.space4),
          Text(CurrencyFormatters.formatMinorUnits(progress.savedPiastres),
              style: Theme.of(context).textTheme.headlineMedium),
          Text(
              AppStrings.goalOfAmount(
                CurrencyFormatters.formatMinorUnits(
                    progress.goal.targetPiastres),
              ),
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppDesignTokens.space3),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDesignTokens.radiusPill),
            child: LinearProgressIndicator(
              value: progress.progressFraction,
              minHeight: AppDesignTokens.space3,
              backgroundColor: colors.onSurface.withValues(alpha: .08),
            ),
          ),
          const SizedBox(height: AppDesignTokens.space2),
          Text('${(progress.progressFraction * 100).round()}%',
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}

class _MetricsCard extends StatelessWidget {
  const _MetricsCard({required this.progress});

  final GoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      (
        AppStrings.goalRemaining,
        CurrencyFormatters.formatMinorUnits(progress.remainingPiastres)
      ),
      (
        AppStrings.goalMonthsLeft,
        progress.monthsLeft == null
            ? AppStrings.goalNotApplicable
            : progress.monthsLeft! <= 0
                ? AppStrings.goalMonthsOverdue
                : AppStrings.goalMonthsValue(progress.monthsLeft!)
      ),
      (
        AppStrings.goalSuggestedMonthlyLabel,
        progress.suggestedMonthlyPiastres == null
            ? AppStrings.goalNotApplicable
            : CurrencyFormatters.formatMinorUnits(
                progress.suggestedMonthlyPiastres!)
      ),
      (
        AppStrings.goalContributedThisMonth,
        CurrencyFormatters.formatMinorUnits(progress.contributedThisMonth)
      ),
    ];
    return GlassCard(
      dark: Theme.of(context).brightness == Brightness.dark,
      padding: const EdgeInsets.all(AppDesignTokens.space4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: AppDesignTokens.space4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(rows[i].$1)),
                const SizedBox(width: AppDesignTokens.space2),
                Flexible(
                  child: Text(rows[i].$2,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NoSavingCategoryCard extends StatelessWidget {
  const _NoSavingCategoryCard({required this.onOpenPlan});

  final VoidCallback onOpenPlan;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      dark: Theme.of(context).brightness == Brightness.dark,
      padding: const EdgeInsets.all(AppDesignTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.goalNoSavingCategoryTitle,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppDesignTokens.space2),
          const Text(AppStrings.goalNoSavingCategoryDescription),
          const SizedBox(height: AppDesignTokens.space2),
          OutlinedButton.icon(
            onPressed: onOpenPlan,
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: const Text(AppStrings.goalOpenBudgetPlan),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ),
    );
  }
}

(String, IconData) _status(GoalStatus status) => switch (status) {
      GoalStatus.completed => (
          AppStrings.goalStatusCompleted,
          Icons.check_circle_outline
        ),
      GoalStatus.onTrack || GoalStatus.noDate => (
          AppStrings.goalStatusOnTrack,
          Icons.trending_up_rounded
        ),
      GoalStatus.behind => (
          AppStrings.goalStatusBehind,
          Icons.trending_down_rounded
        ),
      GoalStatus.overdue => (
          AppStrings.goalStatusOverdue,
          Icons.warning_amber_rounded
        ),
    };
