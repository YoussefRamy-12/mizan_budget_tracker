import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'features/data_protection/data/storage_persistence_service.dart';
import 'features/data_protection/presentation/providers/data_protection_providers.dart';
import 'features/shared/presentation/providers/storage_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  var persistenceStatus = StoragePersistenceStatus.error;
  try {
    persistenceStatus = await requestStoragePersistence();
  } catch (_) {
    // Persistence is an enhancement; the app must still start if it fails.
  }
  try {
    await prefs.setString(storagePersistenceStatusKey, persistenceStatus.name);
  } catch (_) {
    // Keep startup resilient if browser preferences are temporarily unavailable.
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const BudgetGlassApp(),
    ),
  );
}
