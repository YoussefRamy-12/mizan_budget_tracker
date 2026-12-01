import 'package:flutter/foundation.dart';

@immutable
class BudgetPlanCategory {
  const BudgetPlanCategory({
    required this.id,
    required this.name,
    required this.amountMinor,
    this.suggestedName,
  });

  final String id;
  final String name;
  final int amountMinor;
  final String? suggestedName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amountMinor': amountMinor,
        if (suggestedName != null) 'suggestedName': suggestedName,
      };

  factory BudgetPlanCategory.fromJson(Map<String, dynamic> json) =>
      BudgetPlanCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        amountMinor: json['amountMinor'] as int,
        suggestedName: json['suggestedName'] as String?,
      );
}

@immutable
class BudgetPlanBucket {
  const BudgetPlanBucket({
    required this.id,
    required this.name,
    required this.percentage,
    required this.type,
    required this.categories,
  });

  final String id;
  final String name;
  final int percentage;

  /// Either 'spending' or 'saving'.
  final String type;
  final List<BudgetPlanCategory> categories;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'percentage': percentage,
        'type': type,
        'categories': categories.map((category) => category.toJson()).toList(),
      };

  factory BudgetPlanBucket.fromJson(Map<String, dynamic> json) =>
      BudgetPlanBucket(
        id: json['id'] as String,
        name: json['name'] as String,
        percentage: json['percentage'] as int,
        type: json['type'] as String? ?? 'spending',
        categories: (json['categories'] as List? ?? const [])
            .map((item) => BudgetPlanCategory.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

@immutable
class BudgetPlan {
  const BudgetPlan({required this.name, required this.buckets});

  final String name;
  final List<BudgetPlanBucket> buckets;

  Map<String, dynamic> toJson() => {
        'name': name,
        'buckets': buckets.map((bucket) => bucket.toJson()).toList(),
      };

  factory BudgetPlan.fromJson(Map<String, dynamic> json) => BudgetPlan(
        name: json['name'] as String,
        buckets: (json['buckets'] as List)
            .map((item) => BudgetPlanBucket.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}
