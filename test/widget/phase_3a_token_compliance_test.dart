import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('redesigned screens use design tokens instead of the legacy palette',
      () {
    const redesignedScreens = [
      'lib/app/home_shell.dart',
      'lib/features/backup/presentation/dialogs/backup_dialog.dart',
      'lib/features/data_protection/presentation/widgets/data_protection_banners.dart',
      'lib/features/dashboard/presentation/pages/dashboard_page.dart',
      'lib/features/transactions/presentation/pages/transactions_page.dart',
      'lib/features/transactions/presentation/dialogs/add_transaction_dialog.dart',
      'lib/features/transactions/presentation/widgets/transaction_tile.dart',
    ];
    const legacyColors = [
      '#7967F8',
      '#45C7A5',
      '#FF7C85',
      '#9C8CFF',
      '#8A78FF',
      '#8F7CFF',
      '#8E7FFF',
      '#B4A9FF',
      '#8975E8',
    ];

    for (final path in redesignedScreens) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('Colors.')),
          reason: '$path must not use raw Material palette colors.');
      expect(RegExp(r'\bColor\s*\(').hasMatch(source), isFalse,
          reason: '$path must not embed raw color literals.');
      expect(
        source,
        isNot(contains('AppColors.')),
        reason: '$path must use AppDesignTokens or ColorScheme values.',
      );
      for (final color in legacyColors) {
        expect(
          source.toUpperCase(),
          isNot(contains(color)),
          reason: '$path still contains legacy color $color.',
        );
      }
    }
  });
}
