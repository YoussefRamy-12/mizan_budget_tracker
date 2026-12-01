import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/data_sources/budget_storage_data_source.dart';
import '../../data/storage_event_listener.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in ProviderScope');
});

final storageChangesProvider = StreamProvider<int>((ref) {
  return listenForStorageChanges();
});

final budgetStorageDataSourceProvider =
    Provider<BudgetStorageDataSource>((ref) {
  return SharedPreferencesBudgetDataSource(
      ref.watch(sharedPreferencesProvider));
});
