import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

/// A restrained glass surface. Keep usage to one or two high-emphasis
/// surfaces per screen; ordinary cards should use AppCard instead.
class AppGlassSurface extends StatelessWidget {
  const AppGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDesignTokens.space4),
    this.radius = AppDesignTokens.radiusHero,
    this.blurSigma = 6,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final sigma = blurSigma.clamp(0.0, 6.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: dark ? .94 : .97),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: scheme.outline.withValues(alpha: .24),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
