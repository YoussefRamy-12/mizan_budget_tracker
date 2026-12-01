import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.fromLTRB(
      AppDesignTokens.space5,
      AppDesignTokens.space3,
      AppDesignTokens.space5,
      AppDesignTokens.space5,
    ),
  });

  final Widget child;
  final String? title;
  final EdgeInsetsGeometry padding;

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    bool useRootNavigator = false,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      isScrollControlled: isScrollControlled,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      showDragHandle: false,
      sheetAnimationStyle: reduceMotion
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: AppDesignTokens.durationSheet,
              reverseDuration: AppDesignTokens.durationSheet,
              curve: AppDesignTokens.curveSheet,
            ),
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      bottom: true,
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppDesignTokens.radiusHero),
          ),
          border: Border.all(
            color: scheme.outline.withValues(alpha: .2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            if (title != null) ...[
              const SizedBox(height: AppDesignTokens.space4),
              Text(title!, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppDesignTokens.space3),
            ],
            child,
          ],
        ),
      ),
    );
  }
}
