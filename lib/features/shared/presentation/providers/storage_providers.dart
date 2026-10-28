import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/data_sources/budget_storage_data_source.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in ProviderScope');
});

final budgetStorageDataSourceProvider =
    Provider<BudgetStorageDataSource>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SharedPreferencesBudgetDataSource(prefs);
});
