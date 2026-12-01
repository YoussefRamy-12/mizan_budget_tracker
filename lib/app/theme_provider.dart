import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

ThemeMode resolveInitialThemeMode({
  required String? savedThemeMode,
  required bool hasExistingFinancialState,
}) =>
    switch (savedThemeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => hasExistingFinancialState ? ThemeMode.system : ThemeMode.dark,
    };

// Fresh installations default to the product's dark-first appearance.
// Existing installations receive an explicit initial value from main().
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);
