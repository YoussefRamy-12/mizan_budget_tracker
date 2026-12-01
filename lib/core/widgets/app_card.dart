import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDesignTokens.space4),
    this.radius = AppDesignTokens.radiusLarge,
    this.border,
    this.background,
    this.elevation = 0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? border;
  final Color? background;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: background ?? scheme.surface,
      elevation: elevation,
      shadowColor: Colors.black.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: border ?? scheme.outline.withValues(alpha: .22),
          ),
        ),
        child: child,
      ),
    );
  }
}
