import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

/// Backwards-compatible solid card surface for legacy screens.
///
/// The old implementation blurred every card with sigma 18. Glass is now
/// isolated to AppGlassSurface and this widget intentionally stays opaque.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    required this.dark,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22.0,
  });

  final Widget child;
  final bool dark;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final background = dark
        ? AppDesignTokens.darkSurface
        : AppDesignTokens.lightSurface;
    final outline = dark
        ? AppDesignTokens.darkOutline
        : AppDesignTokens.lightOutline;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: outline.withValues(alpha: .22),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .12 : .035),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}
