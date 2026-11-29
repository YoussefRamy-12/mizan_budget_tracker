import 'dart:async';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;
import '../../data/data_sources/budget_storage_data_source.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in ProviderScope');
});

final storageChangesProvider = StreamProvider<int>((ref) {
  final controller = StreamController<int>();
  if (kIsWeb) {
    final listener = ((web.Event event) {
      final storageEvent = event as web.StorageEvent;
      if (storageEvent.key == SharedPreferencesBudgetDataSource.browserStorageKey) {
        controller.add(DateTime.now().microsecondsSinceEpoch);
      }
    }).toJS;
    web.window.addEventListener('storage', listener);
    ref.onDispose(() {
      web.window.removeEventListener('storage', listener);
      controller.close();
    });
  } else {
    ref.onDispose(controller.close);
  }
  return controller.stream;
});

final budgetStorageDataSourceProvider = Provider<BudgetStorageDataSource>((ref) {
  return SharedPreferencesBudgetDataSource(ref.watch(sharedPreferencesProvider));
});
