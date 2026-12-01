import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/theme/app_design_tokens.dart';
import 'package:budget_glass/core/theme/app_theme.dart';

double _contrast(Color foreground, Color background) {
  final values = [foreground.computeLuminance(), background.computeLuminance()]
    ..sort();
  return (values.last + .05) / (values.first + .05);
}

void main() {
  test('dark and light themes use the approved palette', () {
    final dark = AppTheme.buildTheme(Brightness.dark);
    final light = AppTheme.buildTheme(Brightness.light);
    expect(dark.scaffoldBackgroundColor, AppDesignTokens.darkBackground);
    expect(light.scaffoldBackgroundColor, AppDesignTokens.lightBackground);
    expect(dark.colorScheme.primary, AppDesignTokens.accentFill);
    expect(light.colorScheme.primary, AppDesignTokens.lightAccentText);
    expect(
        light.colorScheme.onPrimaryContainer, AppDesignTokens.accentForeground);
  });

  test('every documented text pairing meets WCAG AA', () {
    const darkBackgrounds = [
      AppDesignTokens.darkBackground,
      AppDesignTokens.darkSurface,
      AppDesignTokens.darkElevated,
    ];
    const lightBackgrounds = [
      AppDesignTokens.lightBackground,
      AppDesignTokens.lightSurface,
      AppDesignTokens.lightElevated,
    ];
    for (final background in darkBackgrounds) {
      expect(_contrast(AppDesignTokens.darkText, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.darkMuted, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.darkAccentText, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.darkWarningText, background),
          greaterThanOrEqualTo(4.5));
    }
    for (final background in lightBackgrounds) {
      expect(_contrast(AppDesignTokens.lightText, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.lightMuted, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.lightAccentText, background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppDesignTokens.lightWarningText, background),
          greaterThanOrEqualTo(4.5));
    }
    expect(
        _contrast(AppDesignTokens.accentForeground, AppDesignTokens.accentFill),
        greaterThanOrEqualTo(4.5));
    expect(
        _contrast(
            AppDesignTokens.warningForeground, AppDesignTokens.warningFill),
        greaterThanOrEqualTo(4.5));
  });

  test('Material text colors meet AA against every filled control color', () {
    final dark = AppTheme.buildTheme(Brightness.dark).colorScheme;
    final light = AppTheme.buildTheme(Brightness.light).colorScheme;

    for (final pair in [
      [dark.onPrimary, dark.primary],
      [dark.onPrimaryContainer, dark.primaryContainer],
      [dark.onSecondary, dark.secondary],
      [dark.onSecondaryContainer, dark.secondaryContainer],
      [dark.onError, dark.error],
      [light.onPrimary, light.primary],
      [light.onPrimaryContainer, light.primaryContainer],
      [light.onSecondary, light.secondary],
      [light.onSecondaryContainer, light.secondaryContainer],
      [light.onError, light.error],
    ]) {
      expect(_contrast(pair[0], pair[1]), greaterThanOrEqualTo(4.5));
    }
  });

  test('interactive outlines meet 3:1 non-text contrast on all surfaces', () {
    const darkBackgrounds = [
      AppDesignTokens.darkBackground,
      AppDesignTokens.darkSurface,
      AppDesignTokens.darkElevated,
    ];
    const lightBackgrounds = [
      AppDesignTokens.lightBackground,
      AppDesignTokens.lightSurface,
      AppDesignTokens.lightElevated,
    ];
    for (final background in darkBackgrounds) {
      expect(_contrast(AppDesignTokens.darkOutline, background),
          greaterThanOrEqualTo(3));
    }
    for (final background in lightBackgrounds) {
      expect(_contrast(AppDesignTokens.lightOutline, background),
          greaterThanOrEqualTo(3));
    }
  });
}
