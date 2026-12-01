import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const tabularFigures = <FontFeature>[FontFeature.tabularFigures()];

  static TextStyle numeric({
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) =>
      TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        fontFeatures: tabularFigures,
        height: 1.1,
      );

  static TextTheme apply(TextTheme base) => base.copyWith(
        displayLarge: base.displayLarge?.copyWith(
          fontSize: 48,
          fontWeight: FontWeight.w700,
          fontFeatures: tabularFigures,
          height: 1.05,
        ),
        headlineLarge: base.headlineLarge?.copyWith(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          height: 1.12,
        ),
        headlineMedium: base.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
        headlineSmall: base.headlineSmall?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
        titleMedium: base.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
        titleSmall: base.titleSmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
        bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
        bodySmall: base.bodySmall?.copyWith(fontSize: 12, height: 1.4),
        labelLarge: base.labelLarge?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: base.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      );
}
