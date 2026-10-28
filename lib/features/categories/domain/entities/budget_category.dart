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

  // ignore: non_const_argument_for_const_parameter
  IconData get icon => IconData(iconCode, fontFamily: 'MaterialIcons');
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
