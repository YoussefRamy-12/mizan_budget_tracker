import 'package:flutter/material.dart';
import '../../../../core/money/money_units.dart';

@immutable
class BudgetCategory {
  BudgetCategory(
      {required this.id,
      required this.name,
      required this.iconCode,
      required this.colorValue,
      double monthlyLimit = 0.0})
      : monthlyLimitMinorUnits = MoneyUnits.fromEgp(monthlyLimit);
  const BudgetCategory.minorUnits(
      {required this.id,
      required this.name,
      required this.iconCode,
      required this.colorValue,
      required this.monthlyLimitMinorUnits});
  final String id;
  final String name;
  final int iconCode;
  final int colorValue;
  final int monthlyLimitMinorUnits;
  double get monthlyLimit =>
      monthlyLimitMinorUnits / MoneyUnits.piastresPerPound;

  IconData get icon {
    if (iconCode == Icons.restaurant.codePoint) return Icons.restaurant;
    if (iconCode == Icons.directions_bus.codePoint) return Icons.directions_bus;
    if (iconCode == Icons.shopping_bag.codePoint) return Icons.shopping_bag;
    if (iconCode == Icons.receipt_long.codePoint) return Icons.receipt_long;
    if (iconCode == Icons.favorite.codePoint) return Icons.favorite;
    if (iconCode == Icons.sports_esports.codePoint) return Icons.sports_esports;
    if (iconCode == Icons.more_horiz.codePoint) return Icons.more_horiz;
    return Icons.category;
  }

  Color get color => Color(colorValue);

  BudgetCategory copyWith(
          {String? id,
          String? name,
          int? iconCode,
          int? colorValue,
          double? monthlyLimit,
          int? monthlyLimitMinorUnits}) =>
      BudgetCategory.minorUnits(
          id: id ?? this.id,
          name: name ?? this.name,
          iconCode: iconCode ?? this.iconCode,
          colorValue: colorValue ?? this.colorValue,
          monthlyLimitMinorUnits: monthlyLimitMinorUnits ??
              (monthlyLimit == null
                  ? this.monthlyLimitMinorUnits
                  : MoneyUnits.fromEgp(monthlyLimit)));

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconCode': iconCode,
        'colorValue': colorValue,
        'monthlyLimit': monthlyLimitMinorUnits
      };
  factory BudgetCategory.fromJson(Map<String, dynamic> json) {
    final limit = json['monthlyLimit'];
    if (limit is! int) {
      throw const FormatException(
          'Schema v2 category monthlyLimit must be integer piastres');
    }
    return BudgetCategory.minorUnits(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        iconCode:
            (json['iconCode'] as num?)?.toInt() ?? Icons.category.codePoint,
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF9AA4B8,
        monthlyLimitMinorUnits: limit);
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
          monthlyLimitMinorUnits == other.monthlyLimitMinorUnits;
  @override
  int get hashCode =>
      Object.hash(id, name, iconCode, colorValue, monthlyLimitMinorUnits);
}
