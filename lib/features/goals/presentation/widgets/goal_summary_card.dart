import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../goals/presentation/providers/goal_providers.dart';

class GoalSummaryCard extends ConsumerWidget {
  const GoalSummaryCard({super.key, required this.onOpenGoals});

  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(activeGoalProgressProvider);
    return goalsAsync.when(
      data: (goals) {
        if (goals.isEmpty) return const SizedBox.shrink();
        final saved = goals.fold<BigInt>(
          BigInt.zero,
          (sum, item) => sum + BigInt.from(item.savedPiastres),
        );
        final target = goals.fold<BigInt>(
          BigInt.zero,
          (sum, item) => sum + BigInt.from(item.goal.targetPiastres),
        );
        final fraction = target == BigInt.zero
            ? 0.0
            : (saved.toDouble() / target.toDouble()).clamp(0.0, 1.0);
        final colors = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppDesignTokens.space3),
          child: Semantics(
            button: true,
            label: AppStrings.goalSummarySemantics(
              AppStrings.goalSummaryCount(goals.length),
              (fraction * 100).round(),
            ),
            child: InkWell(
              onTap: onOpenGoals,
              borderRadius: BorderRadius.circular(AppDesignTokens.radiusLarge),
              child: GlassCard(
                dark: Theme.of(context).brightness == Brightness.dark,
                padding: const EdgeInsets.all(AppDesignTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.savings_outlined),
                        const SizedBox(width: AppDesignTokens.space2),
                        Expanded(
                          child: Text(AppStrings.goalSummaryTitle,
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                        Text(AppStrings.goalSummaryCount(goals.length),
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(width: AppDesignTokens.space1),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                    const SizedBox(height: AppDesignTokens.space3),
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AppDesignTokens.radiusPill),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: AppDesignTokens.space2,
                        backgroundColor:
                            colors.onSurface.withValues(alpha: .08),
                      ),
                    ),
                    const SizedBox(height: AppDesignTokens.space1),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text('${(fraction * 100).round()}%',
                          style: Theme.of(context).textTheme.labelMedium),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
