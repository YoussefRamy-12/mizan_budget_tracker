import 'package:flutter/material.dart';
import 'app_design_tokens.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static ThemeData buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = (dark
            ? const ColorScheme.dark(
                primary: AppDesignTokens.accentFill,
                onPrimary: AppDesignTokens.accentForeground,
                primaryContainer: AppDesignTokens.accentFill,
                onPrimaryContainer: AppDesignTokens.accentForeground,
                secondary: AppDesignTokens.warningFill,
                onSecondary: AppDesignTokens.warningForeground,
                secondaryContainer: AppDesignTokens.warningFill,
                onSecondaryContainer: AppDesignTokens.warningForeground,
                error: AppDesignTokens.darkWarningText,
                onError: AppDesignTokens.warningForeground,
                surface: AppDesignTokens.darkSurface,
                onSurface: AppDesignTokens.darkText,
              )
            : const ColorScheme.light(
                primary: AppDesignTokens.lightAccentText,
                onPrimary: AppDesignTokens.white,
                primaryContainer: AppDesignTokens.accentFill,
                onPrimaryContainer: AppDesignTokens.accentForeground,
                secondary: AppDesignTokens.lightWarningText,
                onSecondary: AppDesignTokens.white,
                secondaryContainer: AppDesignTokens.warningFill,
                onSecondaryContainer: AppDesignTokens.warningForeground,
                error: AppDesignTokens.lightWarningText,
                onError: AppDesignTokens.white,
                surface: AppDesignTokens.lightSurface,
                onSurface: AppDesignTokens.lightText,
              ))
        .copyWith(
      onSurfaceVariant:
          dark ? AppDesignTokens.darkMuted : AppDesignTokens.lightMuted,
      outline:
          dark ? AppDesignTokens.darkOutline : AppDesignTokens.lightOutline,
      outlineVariant: dark
          ? AppDesignTokens.darkOutlineVariant
          : AppDesignTokens.lightOutlineVariant,
      surfaceContainerHighest:
          dark ? AppDesignTokens.darkElevated : AppDesignTokens.lightElevated,
      surfaceContainerHigh:
          dark ? AppDesignTokens.darkElevated : AppDesignTokens.lightElevated,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark
          ? AppDesignTokens.darkBackground
          : AppDesignTokens.lightBackground,
      // Retain the current system font until IBM Plex Sans binaries are bundled.
      fontFamily: 'Arial',
      appBarTheme: AppBarTheme(
        backgroundColor: AppDesignTokens.transparent,
        foregroundColor:
            dark ? AppDesignTokens.darkText : AppDesignTokens.lightText,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      iconTheme: IconThemeData(
        color: dark ? AppDesignTokens.darkText : AppDesignTokens.lightText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        constraints: const BoxConstraints(minHeight: 48),
        filled: true,
        fillColor:
            dark ? AppDesignTokens.darkElevated : AppDesignTokens.lightElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMedium),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMedium),
          borderSide: BorderSide(
            color: scheme.outline.withValues(alpha: .35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMedium),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppDesignTokens.space4,
          vertical: AppDesignTokens.space3,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            dark ? AppDesignTokens.darkElevated : AppDesignTokens.lightText,
        contentTextStyle: TextStyle(
          color: dark ? AppDesignTokens.darkText : AppDesignTokens.white,
        ),
      ),
      visualDensity: VisualDensity.standard,
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );

    return base.copyWith(textTheme: AppTypography.apply(base.textTheme));
  }

  static Color legacyAccent(bool dark) =>
      dark ? AppDesignTokens.darkAccentText : AppDesignTokens.lightAccentText;
}
