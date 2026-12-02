import 'package:flutter/material.dart';

abstract final class AppDesignTokens {
  static const transparent = Colors.transparent;
  static const white = Color(0xFFFFFFFF);
  static const darkOutlineVariant = Color(0xFF34404D);
  static const lightOutlineVariant = Color(0xFFB7C0B5);
  static const darkBackground = Color(0xFF0B0F14);
  static const darkSurface = Color(0xFF141A22);
  static const darkElevated = Color(0xFF1B2430);
  static const darkText = Color(0xFFF4F7F0);
  static const darkMuted = Color(0xFFAAB5C2);
  static const darkOutline = Color(0xFF7C8B9C);
  static const lightBackground = Color(0xFFF4F6F2);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightElevated = Color(0xFFEEF2EA);
  static const lightText = Color(0xFF151B17);
  static const lightMuted = Color(0xFF59675B);
  static const lightOutline = Color(0xFF7A857B);
  static const accentFill = Color(0xFFC8F169);
  static const accentForeground = Color(0xFF101810);
  static const darkAccentText = Color(0xFFC8F169);
  static const lightAccentText = Color(0xFF42620B);
  static const warningFill = Color(0xFFFF9A70);
  static const warningForeground = Color(0xFF24140E);
  static const darkWarningText = Color(0xFFFF9A70);
  static const lightWarningText = Color(0xFFA33D1E);

  static const space1 = 4.0;
  static const space2 = 8.0;
  static const space3 = 12.0;
  static const space4 = 16.0;
  static const space5 = 20.0;
  static const space6 = 24.0;
  static const space8 = 32.0;
  static const space10 = 40.0;

  static const radiusSmall = 12.0;
  static const radiusMedium = 16.0;
  static const radiusLarge = 20.0;
  static const radiusHero = 28.0;
  static const radiusPill = 999.0;

  static const elevationCard = 1.0;
  static const elevationFloating = 6.0;

  static const durationFast = Duration(milliseconds: 150);
  static const durationStandard = Duration(milliseconds: 200);
  static const durationPage = Duration(milliseconds: 260);
  static const durationSheet = Duration(milliseconds: 340);
  static const durationCountUp = Duration(milliseconds: 500);
  static const durationProgress = Duration(milliseconds: 450);

  static const curveStandard = Curves.easeOutCubic;
  static const curveEntry = Curves.easeOutQuart;
  static const curveSheet = Curves.easeOutBack;
}
