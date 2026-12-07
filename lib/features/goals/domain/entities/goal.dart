import 'package:flutter/foundation.dart';

import '../../../../core/money/money_units.dart';

@immutable
class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.targetPiastres,
    required this.categoryId,
    required this.createdAt,
    this.targetDate,
    this.isArchived = false,
  });

  final String id;
  final String name;
  final int targetPiastres;
  final DateTime? targetDate;
  final String categoryId;
  final DateTime createdAt;
  final bool isArchived;

  Goal copyWith({
    String? id,
    String? name,
    int? targetPiastres,
    DateTime? targetDate,
    bool clearTargetDate = false,
    String? categoryId,
    DateTime? createdAt,
    bool? isArchived,
  }) =>
      Goal(
        id: id ?? this.id,
        name: name ?? this.name,
        targetPiastres: targetPiastres ?? this.targetPiastres,
        targetDate: clearTargetDate ? null : targetDate ?? this.targetDate,
        categoryId: categoryId ?? this.categoryId,
        createdAt: createdAt ?? this.createdAt,
        isArchived: isArchived ?? this.isArchived,
      );

  void validate() {
    if (id.trim().isEmpty ||
        name.trim().isEmpty ||
        name.length > 40 ||
        targetPiastres <= 0 ||
        targetPiastres > MoneyUnits.maximumSafeMinorUnits ||
        categoryId.trim().isEmpty ||
        (targetDate != null &&
            dateOnly(targetDate!).isBefore(dateOnly(createdAt)))) {
      throw const FormatException('Invalid goal data');
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetPiastres': targetPiastres,
        'targetDate': targetDate == null ? null : dateOnlyKey(targetDate!),
        'categoryId': categoryId,
        'createdAt': dateOnlyKey(createdAt),
        'isArchived': isArchived,
      };

  factory Goal.fromJson(Map<String, dynamic> json) {
    final targetDateValue = json['targetDate'];
    final createdAtValue = json['createdAt'];
    if (json['id'] is! String ||
        json['name'] is! String ||
        json['targetPiastres'] is! int ||
        json['categoryId'] is! String ||
        json['isArchived'] is! bool ||
        !_isDateOnly(createdAtValue) ||
        (targetDateValue != null && !_isDateOnly(targetDateValue))) {
      throw const FormatException('Invalid goal data');
    }
    final goal = Goal(
      id: json['id'] as String,
      name: json['name'] as String,
      targetPiastres: json['targetPiastres'] as int,
      targetDate: targetDateValue == null
          ? null
          : dateOnly(DateTime.parse(targetDateValue as String)),
      categoryId: json['categoryId'] as String,
      createdAt: dateOnly(DateTime.parse(createdAtValue as String)),
      isArchived: json['isArchived'] as bool,
    );
    goal.validate();
    return goal;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Goal &&
          id == other.id &&
          name == other.name &&
          targetPiastres == other.targetPiastres &&
          targetDate == other.targetDate &&
          categoryId == other.categoryId &&
          createdAt == other.createdAt &&
          isArchived == other.isArchived;

  @override
  int get hashCode => Object.hash(
      id, name, targetPiastres, targetDate, categoryId, createdAt, isArchived);
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String dateOnlyKey(DateTime value) {
  final date = dateOnly(value);
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

bool _isDateOnly(Object? value) =>
    value is String &&
    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
    DateTime.tryParse(value) != null &&
    dateOnly(DateTime.parse(value)).toIso8601String().substring(0, 10) == value;
