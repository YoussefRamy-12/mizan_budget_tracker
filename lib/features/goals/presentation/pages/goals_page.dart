import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../domain/entities/goal.dart';
import '../../domain/services/goal_calculator.dart';
import '../providers/goal_providers.dart';
import 'goal_detail_page.dart';
import 'goal_form_page.dart';

class GoalsPage extends ConsumerWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(allGoalProgressProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return goalsAsync.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded),
            const SizedBox(height: AppDesignTokens.space2),
            const Text(AppStrings.goalLoadFailed),
            const SizedBox(height: AppDesignTokens.space2),
            OutlinedButton(
              onPressed: () => ref.invalidate(allGoalProgressProvider),
              child: const Text(AppStrings.goalRetry),
            ),
          ],
        ),
      ),
      data: (allGoals) {
        final active = allGoals.where((p) => !p.goal.isArchived).toList();
        final archived = allGoals.where((p) => p.goal.isArchived).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.goalsTitle,
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: AppDesignTokens.space1),
                      Text(AppStrings.goalsSubtitle,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  )),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openForm(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text(AppStrings.goalCreateAction),
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                ),
              ],
            ),
            const SizedBox(height: AppDesignTokens.space4),
            if (active.isEmpty)
              GlassCard(
                dark: dark,
                padding: const EdgeInsets.all(AppDesignTokens.space6),
                child: Column(
                  children: [
                    Icon(Icons.savings_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(height: AppDesignTokens.space3),
                    Text(AppStrings.goalEmptyTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                        textAlign: TextAlign.center),
                    const SizedBox(height: AppDesignTokens.space2),
                    Text(AppStrings.goalEmptyDescription,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: AppDesignTokens.space3),
                    FilledButton.icon(
                      onPressed: () => _openForm(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text(AppStrings.goalCreateAction),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...active.map((progress) => Padding(
                    padding:
                        const EdgeInsets.only(bottom: AppDesignTokens.space3),
                    child: _GoalCard(
                      progress: progress,
                      dark: dark,
                      onTap: () => _openDetail(context, ref, progress),
                    ),
                  )),
            if (archived.isNotEmpty) ...[
              const SizedBox(height: AppDesignTokens.space2),
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(AppStrings.goalArchivedSection(archived.length),
                      style: Theme.of(context).textTheme.titleMedium),
                  children: [
                    for (final progress in archived)
                      Padding(
                        padding: const EdgeInsets.only(
                            bottom: AppDesignTokens.space3),
                        child: _GoalCard(
                          progress: progress,
                          dark: dark,
                          onTap: () => _openDetail(context, ref, progress),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _openForm(BuildContext context, WidgetRef ref,
      {Goal? goal}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => GoalFormPage(goal: goal)),
    );
    ref.invalidate(allGoalProgressProvider);
  }

  Future<void> _openDetail(
    BuildContext context,
    WidgetRef ref,
    GoalProgress progress,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => GoalDetailPage(goalId: progress.goal.id)),
    );
    ref.invalidate(allGoalProgressProvider);
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.progress,
    required this.dark,
    required this.onTap,
  });

  final GoalProgress progress;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = _goalStatusPresentation(progress.status);
    return Semantics(
      button: true,
      label: AppStrings.goalCardSemantics(
        progress.goal.name,
        CurrencyFormatters.formatMinorUnits(progress.savedPiastres),
        CurrencyFormatters.formatMinorUnits(progress.goal.targetPiastres),
        status.label,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusLarge),
        child: GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(AppDesignTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(progress.goal.name,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: AppDesignTokens.space2),
                  Icon(status.icon,
                      size: AppDesignTokens.iconSmall,
                      color: colors.onSurfaceVariant),
                  const SizedBox(width: AppDesignTokens.space1),
                  Flexible(
                    child: Text(status.label,
                        style: Theme.of(context).textTheme.labelLarge,
                        textAlign: TextAlign.end),
                  ),
                ],
              ),
              if (progress.isCompleted) ...[
                const SizedBox(height: AppDesignTokens.space1),
                Text(AppStrings.goalReached,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        )),
              ],
              const SizedBox(height: AppDesignTokens.space3),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppDesignTokens.space2,
                runSpacing: AppDesignTokens.space1,
                children: [
                  Text(
                    CurrencyFormatters.formatMinorUnits(progress.savedPiastres),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    AppStrings.goalOfAmount(
                      CurrencyFormatters.formatMinorUnits(
                          progress.goal.targetPiastres),
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesignTokens.space2),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDesignTokens.radiusPill),
                child: LinearProgressIndicator(
                  value: progress.progressFraction,
                  minHeight: AppDesignTokens.space2,
                  backgroundColor: colors.onSurface.withValues(alpha: .08),
                ),
              ),
              const SizedBox(height: AppDesignTokens.space1),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text('${(progress.progressFraction * 100).round()}%',
                    style: Theme.of(context).textTheme.labelMedium),
              ),
              if (progress.goal.targetDate != null) ...[
                const SizedBox(height: AppDesignTokens.space2),
                Text(
                  progress.suggestedMonthlyPiastres == null
                      ? AppStrings.goalSuggestedMonthlyUnavailable
                      : AppStrings.goalSuggestedMonthly(
                          CurrencyFormatters.formatMinorUnits(
                            progress.suggestedMonthlyPiastres!,
                          ),
                        ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

({String label, IconData icon}) _goalStatusPresentation(GoalStatus status) {
  return switch (status) {
    GoalStatus.completed => (
        label: AppStrings.goalStatusCompleted,
        icon: Icons.check_circle_outline
      ),
    GoalStatus.onTrack || GoalStatus.noDate => (
        label: AppStrings.goalStatusOnTrack,
        icon: Icons.trending_up_rounded
      ),
    GoalStatus.behind => (
        label: AppStrings.goalStatusBehind,
        icon: Icons.trending_down_rounded
      ),
    GoalStatus.overdue => (
        label: AppStrings.goalStatusOverdue,
        icon: Icons.warning_amber_rounded
      ),
  };
}
