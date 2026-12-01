import 'package:flutter/material.dart';
import '../strings/app_strings.dart';
import '../theme/app_design_tokens.dart';

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    this.width,
    this.height = 14,
    this.radius = AppDesignTokens.radiusSmall,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: scheme.onSurface.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({
    super.key,
    this.rows = 3,
    this.showHeader = true,
  });

  final int rows;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppStrings.loadingContent,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader) ...[
            const SkeletonBlock(width: 148, height: 24),
            const SizedBox(height: AppDesignTokens.space4),
          ],
          for (var index = 0; index < rows; index++) ...[
            Row(
              children: [
                const SkeletonBlock(width: 44, height: 44, radius: 22),
                const SizedBox(width: AppDesignTokens.space3),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBlock(width: 130, height: 14),
                      SizedBox(height: 8),
                      SkeletonBlock(width: 88, height: 11),
                    ],
                  ),
                ),
                const SkeletonBlock(width: 62, height: 16),
              ],
            ),
            if (index != rows - 1)
              const SizedBox(height: AppDesignTokens.space4),
          ],
        ],
      ),
    );
  }
}
