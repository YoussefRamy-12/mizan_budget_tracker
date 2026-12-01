import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 68,
    this.strokeWidth = 7,
    this.label,
    this.semanticLabel,
    this.color,
  });

  final double value;
  final double size;
  final double strokeWidth;
  final Widget? label;
  final String? semanticLabel;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = value.clamp(0.0, 1.0).toDouble();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: semanticLabel,
      value: (target * 100).round().toString() + '%',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: reduceMotion ? target : 0, end: target),
          duration: reduceMotion
              ? Duration.zero
              : AppDesignTokens.durationProgress,
          curve: AppDesignTokens.curveStandard,
          builder: (context, progress, _) => SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: 1,
                    strokeWidth: strokeWidth,
                    color: scheme.outline.withValues(alpha: .22),
                  ),
                ),
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: strokeWidth,
                    strokeCap: StrokeCap.round,
                    color: color ?? scheme.primary,
                    backgroundColor: Colors.transparent,
                  ),
                ),
                if (label != null) label!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
