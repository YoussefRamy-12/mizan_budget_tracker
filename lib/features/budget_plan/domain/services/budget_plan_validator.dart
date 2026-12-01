import 'dart:convert';

class BudgetPlanValidator {
  static const int maximumFileSizeBytes = 256 * 1024;
  static const int maximumBuckets = 12;
  static const int maximumCategoriesPerPlan = 30;
  static const int maximumNameLength = 40;

  static Map<String, dynamic> parse(String source) {
    if (utf8.encode(source).length > maximumFileSizeBytes) {
      throw const FormatException('Plan file exceeds 256 KB.');
    }
    final dynamic decoded = jsonDecode(source);
    if (decoded is! Map) throw const FormatException('Plan must be an object.');
    final map = Map<String, dynamic>.from(decoded);
    if (map['planVersion'] is! int ||
        map['planVersion'] != 1 ||
        map['name'] is! String ||
        map['buckets'] is! List) {
      throw const FormatException('Unsupported or malformed plan format.');
    }
    _validateName(map['name'] as String, 'Plan name');
    final buckets = map['buckets'] as List;
    if (buckets.isEmpty || buckets.length > maximumBuckets) {
      throw const FormatException('Plan must contain 1–12 buckets.');
    }
    var total = 0;
    var categoryCount = 0;
    final ids = <String>{};
    for (var index = 0; index < buckets.length; index++) {
      final item = buckets[index];
      if (item is! Map) throw const FormatException('Invalid bucket.');
      final bucket = Map<String, dynamic>.from(item);
      final id = bucket['id'] ?? 'bucket_$index';
      final name = bucket['name'];
      final percent = bucket['percent'];
      if (id is! String || id.trim().isEmpty || !ids.add(id)) {
        throw const FormatException(
            'Bucket IDs must be unique non-empty text when supplied.');
      }
      if (name is! String) throw const FormatException('Invalid bucket name.');
      _validateName(name, 'Bucket name');
      if (percent is! int || percent < 1 || percent > 100) {
        throw const FormatException(
            'Percentages must be integers from 1 to 100.');
      }
      total += percent;
      final suggested = bucket['suggestedCategoryNames'];
      if (suggested != null) {
        if (suggested is! List || suggested.any((value) => value is! String)) {
          throw const FormatException('Suggested category names must be text.');
        }
        for (final value in suggested.cast<String>()) {
          _validateName(value, 'Category name');
        }
        categoryCount += suggested.length;
      }
    }
    if (total != 100) {
      throw const FormatException(
          'Bucket percentages must total exactly 100%.');
    }
    if (categoryCount > maximumCategoriesPerPlan) {
      throw const FormatException('A plan may suggest at most 30 categories.');
    }
    // Return only known fields. Unknown fields are intentionally ignored.
    return {
      'planVersion': 1,
      'name': map['name'],
      'buckets': buckets.asMap().entries.map((entry) {
        final bucket = Map<String, dynamic>.from(entry.value as Map);
        final id = bucket['id'] ?? 'bucket_${entry.key}';
        return {
          'id': id,
          'name': bucket['name'],
          'percent': bucket['percent'],
          if (bucket['type'] != null) 'type': bucket['type'],
          if (bucket['suggestedCategoryNames'] != null)
            'suggestedCategoryNames': bucket['suggestedCategoryNames'],
        };
      }).toList(),
    };
  }

  static void _validateName(String value, String label) {
    final name = value.trim();
    if (name.isEmpty ||
        name.length > maximumNameLength ||
        RegExp(r'[<>\x00-\x1F]').hasMatch(name)) {
      throw FormatException('$label must be plain text of 1–40 characters.');
    }
  }
}
