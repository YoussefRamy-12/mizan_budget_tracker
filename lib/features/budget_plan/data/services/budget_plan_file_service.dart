import 'dart:convert';
import 'package:intl/intl.dart';
import '../../../backup/data/services/file_handler.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';

class BudgetPlanFileService {
  const BudgetPlanFileService(this._storage);

  final BudgetStorageDataSource _storage;

  Future<String> exportCurrentPlanJson() async {
    final state = await _storage.loadState();
    final plan = state.settings['plan'];
    if (plan is! Map || plan['buckets'] is! List) {
      throw StateError('There is no saved budget plan to export.');
    }
    final categories = {
      for (final category in state.categories) category.id: category,
    };
    final buckets = <Map<String, dynamic>>[];
    for (final item in plan['buckets'] as List) {
      if (item is! Map) continue;
      final bucket = Map<String, dynamic>.from(item);
      final categoryIds =
          (bucket['categoryIds'] as List? ?? const []).whereType<String>();
      final names = categoryIds
          .map((id) => categories[id]?.name)
          .whereType<String>()
          .toList();
      buckets.add({
        'id': bucket['id'],
        'name': bucket['name'],
        'percent': bucket['percentage'],
        'type': bucket['type'],
        if (names.isNotEmpty) 'suggestedCategoryNames': names,
      });
    }
    return const JsonEncoder.withIndent('  ').convert({
      'planVersion': 1,
      'name': plan['name'],
      'buckets': buckets,
    });
  }

  Future<void> downloadCurrentPlan() async {
    final json = await exportCurrentPlanJson();
    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
    await FileHandler.downloadJson(
      fileName: 'mizan_plan_$stamp.json',
      content: json,
    );
  }
}
