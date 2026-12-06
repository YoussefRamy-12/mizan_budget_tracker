import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../domain/calculations/pace_calculator.dart';
import '../providers/pace_providers.dart';

class CategoryPaceIndicator extends ConsumerWidget {
  const CategoryPaceIndicator({
    super.key,
    required this.categoryId,
    this.fallback,
  });

  final String categoryId;
  final Widget? fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(paceResultProvider).valueOrNull;
    final category = result?.categoriesById[categoryId];
    if (category == null) return fallback ?? const SizedBox.shrink();
    return PaceIndicator(result: category);
  }
}

class PaceIndicator extends StatelessWidget {
  const PaceIndicator({
    super.key,
    required this.result,
  });

  final PaceCategoryResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = switch (result.status) {
      PaceStatus.onTrack => colors.tertiary,
      PaceStatus.watch => colors.secondary,
      PaceStatus.overPace || PaceStatus.exceeded => colors.error,
      null => colors.onSurfaceVariant,
    };
    // The fill and marker share the flexible-budget scale; fixed bills have
    // already been reserved when flexibleLimit is calculated.
    final actualFraction = result.status == null
        ? 0.0
        : result.flexibleLimitMinorUnits <= 0
            ? (result.status == PaceStatus.exceeded ? 1.0 : 0.0)
            : (result.flexibleSpentMinorUnits / result.flexibleLimitMinorUnits)
                .clamp(0.0, 1.0)
                .toDouble();
    final expectedFraction = result.flexibleLimitMinorUnits <= 0
        ? 0.0
        : (result.expectedFlexibleSpentMinorUnits /
                result.flexibleLimitMinorUnits)
            .clamp(0.0, 1.0)
            .toDouble();
    final label = _statusLabel(result.status);
    final icon = _statusIcon(result.status);

    return Padding(
      padding: const EdgeInsets.only(top: AppDesignTokens.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: AppStrings.paceProgressSemantics(label),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxMarkerStart =
                    constraints.maxWidth > 2 ? constraints.maxWidth - 2 : 0.0;
                return SizedBox(
                  height: 9,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            AppDesignTokens.radiusSmall,
                          ),
                          child: LinearProgressIndicator(
                            value: actualFraction,
                            minHeight: 5,
                            color: statusColor,
                            backgroundColor:
                                colors.onSurface.withValues(alpha: .07),
                          ),
                        ),
                      ),
                      if (result.limitMinorUnits > 0)
                        PositionedDirectional(
                          start: (constraints.maxWidth * expectedFraction - 1)
                              .clamp(0.0, maxMarkerStart)
                              .toDouble(),
                          top: 0,
                          bottom: 0,
                          child: Tooltip(
                            message: AppStrings.paceExpectedByToday,
                            child: Container(
                              width: 2,
                              decoration: BoxDecoration(
                                color: colors.onSurface,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppDesignTokens.space1),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: statusColor),
              const SizedBox(width: AppDesignTokens.space1),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _statusLabel(PaceStatus? status) => switch (status) {
        PaceStatus.onTrack => AppStrings.paceOnTrack,
        PaceStatus.watch => AppStrings.paceWatch,
        PaceStatus.overPace => AppStrings.paceOverPace,
        PaceStatus.exceeded => AppStrings.paceExceeded,
        null => AppStrings.paceNoLimit,
      };

  IconData _statusIcon(PaceStatus? status) => switch (status) {
        PaceStatus.onTrack => Icons.check_circle_outline,
        PaceStatus.watch => Icons.visibility_outlined,
        PaceStatus.overPace => Icons.trending_up_rounded,
        PaceStatus.exceeded => Icons.warning_amber_rounded,
        null => Icons.remove_circle_outline,
      };
}
