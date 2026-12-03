import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget_glass/features/data_protection/presentation/widgets/data_protection_banners.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows Never backed up when the setting is null', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final state = await storage.loadState();
    await storage.saveState(state);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          budgetStorageDataSourceProvider.overrideWithValue(storage),
        ],
        child: const MaterialApp(
          home: Scaffold(body: BackupStatusText()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Never backed up'), findsOneWidget);
  });

  testWidgets('shows the date stored in settings', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final state = await storage.loadState();
    final exportedAt = DateTime(2026, 11, 28, 15, 45);
    await storage.saveState(
      state.copyWith(
        settings: {
          ...state.settings,
          'lastBackupExportedAt': exportedAt.toIso8601String(),
        },
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          budgetStorageDataSourceProvider.overrideWithValue(storage),
        ],
        child: const MaterialApp(
          home: Scaffold(body: BackupStatusText()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Last backup: 28 Nov 2026, 15:45'), findsOneWidget);
  });
}
