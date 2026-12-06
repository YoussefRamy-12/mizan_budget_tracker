import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../domain/calculations/pace_calculator.dart';
import '../providers/pace_providers.dart';

class PlanHealthChip extends ConsumerWidget {
  const PlanHealthChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(paceResultProvider).valueOrNull;
    if (result == null ||
        !result.categories.any((category) => category.limitMinorUnits > 0)) {
      return const SizedBox.shrink();
    }

    final health = result.planHealth;
    final colors = Theme.of(context).colorScheme;
    final tint = switch (health.status) {
      PlanHealthStatus.healthy => colors.tertiary,
      PlanHealthStatus.attention => colors.secondary,
      PlanHealthStatus.offTrack => colors.error,
    };
    final icon = switch (health.status) {
      PlanHealthStatus.healthy => Icons.check_circle_outline,
      PlanHealthStatus.attention => Icons.visibility_outlined,
      PlanHealthStatus.offTrack => Icons.warning_amber_rounded,
    };
    final label = switch (health.status) {
      PlanHealthStatus.healthy => AppStrings.planHealthHealthy,
      PlanHealthStatus.attention => AppStrings.planHealthAttention,
      PlanHealthStatus.offTrack => AppStrings.planHealthOffTrack,
    };

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppDesignTokens.space4),
        child: ActionChip(
          avatar: Icon(icon, size: 17, color: tint),
          label: Text(label),
          labelStyle: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.w700,
          ),
          side: BorderSide(color: tint.withValues(alpha: .45)),
          backgroundColor: tint.withValues(alpha: .09),
          onPressed: () => showPlanHealthSheet(context, result),
        ),
      ),
    );
  }
}

void showPlanHealthSheet(BuildContext context, PaceResult result) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => PlanHealthSheet(result: result),
  );
}

class PlanHealthSheet extends StatelessWidget {
  const PlanHealthSheet({super.key, required this.result});

  final PaceResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final health = result.planHealth;
    final description = switch (health.status) {
      PlanHealthStatus.healthy => AppStrings.planHealthHealthyDescription,
      PlanHealthStatus.attention => AppStrings.planHealthAttentionDescription,
      PlanHealthStatus.offTrack => AppStrings.planHealthOffTrackDescription,
    };
    final spendingBuckets =
        result.buckets.where((bucket) => !bucket.isSavings).toList();
    final savingsBuckets =
        result.buckets.where((bucket) => bucket.isSavings).toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDesignTokens.space5,
          AppDesignTokens.space2,
          AppDesignTokens.space5,
          AppDesignTokens.space6,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppStrings.planHealthTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppDesignTokens.space2),
              Text(
                description,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              if (health.safeToSpendOverspent) ...[
                const SizedBox(height: AppDesignTokens.space2),
                Text(
                  AppStrings.planHealthSharedPoolWarning,
                  style: TextStyle(
                    color: colors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppDesignTokens.space4),
              Text(
                AppStrings.planHealthCategoriesHeading,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppDesignTokens.space2),
              if (health.drivers.isEmpty)
                Text(
                  AppStrings.planHealthNoDrivers,
                  style: TextStyle(color: colors.onSurfaceVariant),
                )
              else
                ...health.drivers.map((category) {
                  final detail = _categoryDetail(category);
                  final icon = switch (category.status) {
                    PaceStatus.exceeded => Icons.warning_amber_rounded,
                    PaceStatus.overPace => Icons.trending_up_rounded,
                    PaceStatus.watch => Icons.visibility_outlined,
                    PaceStatus.onTrack || null => Icons.info_outline,
                  };
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: colors.onSurfaceVariant),
                    title: Text(category.name),
                    subtitle: Text(detail),
                  );
                }),
              if (spendingBuckets.isNotEmpty) ...[
                const SizedBox(height: AppDesignTokens.space3),
                Text(
                  AppStrings.planHealthBucketHeading,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppDesignTokens.space2),
                ...spendingBuckets.map(
                  (bucket) => Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDesignTokens.space2,
                    ),
                    child: Text(
                      AppStrings.planHealthBucketSummary(
                        bucket.name,
                        _bucketStatus(bucket.status),
                        CurrencyFormatters.formatMinorUnits(
                          bucket.spentMinorUnits,
                        ),
                        CurrencyFormatters.formatMinorUnits(
                          bucket.limitMinorUnits,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (savingsBuckets.isNotEmpty) ...[
                const SizedBox(height: AppDesignTokens.space3),
                Text(
                  AppStrings.planHealthSavingsHeading,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppDesignTokens.space2),
                ...savingsBuckets.map((bucket) {
                  final target = bucket.contributionTargetMinorUnits;
                  final progress = bucket.contributionProgress;
                  return Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDesignTokens.space3,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          target > 0
                              ? AppStrings.planHealthSavingsSummary(
                                  bucket.name,
                                  CurrencyFormatters.formatMinorUnits(
                                    bucket.contributedMinorUnits,
                                  ),
                                  CurrencyFormatters.formatMinorUnits(target),
                                )
                              : AppStrings.planHealthSavingsNoTarget(
                                  bucket.name,
                                ),
                        ),
                        if (progress != null) ...[
                          const SizedBox(height: AppDesignTokens.space1),
                          LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor:
                                colors.onSurface.withValues(alpha: .08),
                            color: colors.tertiary,
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _categoryDetail(PaceCategoryResult category) {
    if (category.status == PaceStatus.exceeded) {
      return AppStrings.planHealthExceededDriver(
        category.name,
        CurrencyFormatters.formatMinorUnits(category.overLimitMinorUnits),
      );
    }
    if ((category.status == PaceStatus.watch ||
            category.status == PaceStatus.overPace) &&
        category.aheadOfPaceMinorUnits > 0) {
      return AppStrings.planHealthAheadDriver(
        category.name,
        CurrencyFormatters.formatMinorUnits(
          category.aheadOfPaceMinorUnits,
        ),
      );
    }
    return AppStrings.planHealthSharedPoolDriver(category.name);
  }

  String _bucketStatus(PaceStatus? status) => switch (status) {
        PaceStatus.onTrack => AppStrings.paceOnTrack,
        PaceStatus.watch => AppStrings.paceWatch,
        PaceStatus.overPace => AppStrings.paceOverPace,
        PaceStatus.exceeded => AppStrings.paceExceeded,
        null => AppStrings.paceNoLimit,
      };
}
