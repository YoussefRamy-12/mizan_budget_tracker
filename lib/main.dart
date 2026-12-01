import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/theme_provider.dart';
import 'features/data_protection/data/storage_persistence_service.dart';
import 'features/data_protection/presentation/providers/data_protection_providers.dart';
import 'features/shared/data/data_sources/budget_storage_data_source.dart';
import 'features/shared/presentation/providers/storage_providers.dart';

void main() {
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('Flutter framework error: ' + details.exceptionAsString());
    };

    PlatformDispatcher.instance.onError = (error, stackTrace) {
      debugPrint('Uncaught platform error: $error\n$stackTrace');
      return true;
    };

    ErrorWidget.builder = (details) => const _FriendlyErrorWidget();

    late final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (error, stackTrace) {
      debugPrint(
          'Mizan startup failed while opening local storage: $error\n$stackTrace');
      runApp(const _StartupErrorApp());
      return;
    }

    // Theme is a UI preference, separate from the financial state/schema.
    // Honor a pre-existing preference key if one exists. Existing data users
    // without one retain the former system appearance; fresh installs use dark.
    final savedTheme = prefs.getString('mizan_theme_mode');
    final hasExistingFinancialState =
        prefs.getString(SharedPreferencesBudgetDataSource.storageKey) != null;
    final initialThemeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => hasExistingFinancialState ? ThemeMode.system : ThemeMode.dark,
    };

    var persistenceStatus = StoragePersistenceStatus.error;
    try {
      persistenceStatus = await requestStoragePersistence();
    } catch (error, stackTrace) {
      debugPrint(
          'Could not request persistent browser storage: $error\n$stackTrace');
    }
    try {
      await prefs.setString(
          storagePersistenceStatusKey, persistenceStatus.name);
    } catch (error) {
      debugPrint('Could not save browser persistence status: $error');
    }

    runApp(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          themeModeProvider.overrideWith((ref) => initialThemeMode),
        ],
        child: const BudgetGlassApp(),
      ),
    );
  }, (error, stackTrace) {
    debugPrint('Uncaught zone error: $error\n$stackTrace');
  });
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: _FriendlyErrorWidget()),
    );
  }
}

class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Color(0xFF0B0F14),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFFF9A70),
                  size: 42,
                ),
                SizedBox(height: 16),
                Text(
                  'Something went wrong',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFF4F7F0),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Mizan could not display this part of the app. Please reload and try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFAAB5C2)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
