import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';

class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppDesignTokens.radiusPill),
    );
    return Material(
      color: selected
          ? AppDesignTokens.accentFill
          : scheme.surfaceContainerHighest,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: FilterChip(
        label: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? AppDesignTokens.accentFill
                : scheme.surfaceContainerHighest,
            borderRadius:
                BorderRadius.circular(AppDesignTokens.radiusPill),
          ),
          child: Text(label),
        ),
        avatar: icon == null ? null : Icon(icon, size: 17),
        selected: selected,
        onSelected: onSelected,
        showCheckmark: false,
        labelStyle: TextStyle(
          color: selected ? AppDesignTokens.accentForeground : scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        selectedColor: AppDesignTokens.transparent,
        backgroundColor: AppDesignTokens.transparent,
        side: BorderSide(
          color: selected
              ? AppDesignTokens.accentFill
              : scheme.outline.withValues(alpha: .5),
        ),
        shape: shape,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }
}
