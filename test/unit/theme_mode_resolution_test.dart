import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/app/theme_provider.dart';

void main() {
  test('honors an existing saved light theme preference', () {
    expect(
      resolveInitialThemeMode(
        savedThemeMode: 'light',
        hasExistingFinancialState: true,
      ),
      ThemeMode.light,
    );
  });

  test('honors an existing saved dark theme preference', () {
    expect(
      resolveInitialThemeMode(
        savedThemeMode: 'dark',
        hasExistingFinancialState: true,
      ),
      ThemeMode.dark,
    );
  });

  test('existing users without a saved preference retain system appearance',
      () {
    expect(
      resolveInitialThemeMode(
        savedThemeMode: null,
        hasExistingFinancialState: true,
      ),
      ThemeMode.system,
    );
  });

  test('new users default to dark', () {
    expect(
      resolveInitialThemeMode(
        savedThemeMode: null,
        hasExistingFinancialState: false,
      ),
      ThemeMode.dark,
    );
  });
}
