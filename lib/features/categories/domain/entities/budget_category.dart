import 'package:flutter/material.dart';

@immutable
class BudgetCategory {
  const BudgetCategory({
    required this.id,
    required this.name,
    required this.iconCode,
    required this.colorValue,
    this.monthlyLimit = 0.0,
  });

  final String id;
  final String name;
  final int iconCode;
  final int colorValue;
  final double monthlyLimit;

  /// Resolves persisted icon code points to compile-time constants so Flutter
  /// can safely tree-shake the Material Icons font for web release builds.
  ///
  /// The app currently offers this fixed icon set for categories. Unknown
  /// values (for example, from an older or external backup) use a safe
  /// category icon instead of constructing a non-constant IconData.
  IconData get icon {
    if (iconCode == Icons.restaurant.codePoint) return Icons.restaurant;
    if (iconCode == Icons.directions_bus.codePoint) {
      return Icons.directions_bus;
    }
    if (iconCode == Icons.shopping_bag.codePoint) return Icons.shopping_bag;
    if (iconCode == Icons.receipt_long.codePoint) return Icons.receipt_long;
    if (iconCode == Icons.favorite.codePoint) return Icons.favorite;
    if (iconCode == Icons.sports_esports.codePoint) return Icons.sports_esports;
    if (iconCode == Icons.more_horiz.codePoint) return Icons.more_horiz;
    return Icons.category;
  }

  Color get color => Color(colorValue);

  BudgetCategory copyWith({
    String? id,
    String? name,
    int? iconCode,
    int? colorValue,
    double? monthlyLimit,
  }) {
    return BudgetCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconCode': iconCode,
        'colorValue': colorValue,
        'monthlyLimit': monthlyLimit,
      };

  factory BudgetCategory.fromJson(Map<String, dynamic> json) {
    return BudgetCategory(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      iconCode: (json['iconCode'] as num?)?.toInt() ?? Icons.category.codePoint,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF9AA4B8,
      monthlyLimit: (json['monthlyLimit'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BudgetCategory &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          iconCode == other.iconCode &&
          colorValue == other.colorValue &&
          monthlyLimit == other.monthlyLimit;

  @override
  int get hashCode => Object.hash(id, name, iconCode, colorValue, monthlyLimit);
}
