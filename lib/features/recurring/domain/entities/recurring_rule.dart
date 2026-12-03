import 'package:flutter/foundation.dart';

import '../../../../core/money/money_units.dart';
import '../../../transactions/domain/entities/tx_type.dart';

enum RecurrenceFrequency { daily, weekly, monthly, yearly }

@immutable
class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.type,
    required this.amountMinorUnits,
    required this.categoryId,
    required this.title,
    this.note = '',
    required this.frequency,
    this.interval = 1,
    required this.startDate,
    this.endDate,
    this.isPaused = false,
    required this.lastPostedDate,
  });

  final String id;
  final TxType type;
  final int amountMinorUnits;
  final String categoryId;
  final String title;
  final String note;
  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isPaused;
  final DateTime lastPostedDate;

  double get amount => amountMinorUnits / MoneyUnits.piastresPerPound;

  RecurringRule copyWith({
    String? id,
    TxType? type,
    int? amountMinorUnits,
    String? categoryId,
    String? title,
    String? note,
    RecurrenceFrequency? frequency,
    int? interval,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    bool? isPaused,
    DateTime? lastPostedDate,
  }) =>
      RecurringRule(
        id: id ?? this.id,
        type: type ?? this.type,
        amountMinorUnits: amountMinorUnits ?? this.amountMinorUnits,
        categoryId: categoryId ?? this.categoryId,
        title: title ?? this.title,
        note: note ?? this.note,
        frequency: frequency ?? this.frequency,
        interval: interval ?? this.interval,
        startDate: dateOnly(startDate ?? this.startDate),
        endDate: clearEndDate
            ? null
            : endDate == null
                ? this.endDate
                : dateOnly(endDate),
        isPaused: isPaused ?? this.isPaused,
        lastPostedDate: dateOnly(lastPostedDate ?? this.lastPostedDate),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amountMinorUnits,
        'categoryId': categoryId,
        'title': title,
        'note': note,
        'frequency': frequency.name,
        'interval': interval,
        'startDate': dateOnlyKey(startDate),
        'endDate': endDate == null ? null : dateOnlyKey(endDate!),
        'isPaused': isPaused,
        'lastPostedDate': dateOnlyKey(lastPostedDate),
      };

  factory RecurringRule.fromJson(Map<String, dynamic> json) {
    final amount = json['amount'];
    final interval = json['interval'] ?? 1;
    final start = json['startDate'];
    final lastPosted = json['lastPostedDate'];
    final end = json['endDate'];
    if (amount is! int ||
        amount <= 0 ||
        amount > MoneyUnits.maximumSafeMinorUnits ||
        interval is! int ||
        interval < 1 ||
        interval > 366 ||
        json['id'] is! String ||
        (json['id'] as String).trim().isEmpty ||
        json['categoryId'] is! String ||
        (json['categoryId'] as String).trim().isEmpty ||
        json['title'] is! String ||
        (json['title'] as String).trim().isEmpty ||
        json['type'] is! String ||
        !{'income', 'expense'}.contains(json['type']) ||
        json['frequency'] is! String ||
        !RecurrenceFrequency.values.any((f) => f.name == json['frequency']) ||
        !_isDateOnly(start) ||
        !_isDateOnly(lastPosted) ||
        (end != null && !_isDateOnly(end)) ||
        (json['note'] != null && json['note'] is! String) ||
        (json['isPaused'] != null && json['isPaused'] is! bool)) {
      throw const FormatException('Invalid recurring rule data');
    }
    final startDate = dateOnly(DateTime.parse(start as String));
    final endDate =
        end == null ? null : dateOnly(DateTime.parse(end as String));
    if (endDate != null && endDate.isBefore(startDate)) {
      throw const FormatException('Recurring rule endDate precedes startDate');
    }
    return RecurringRule(
      id: json['id'] as String,
      type: TxType.fromString(json['type'] as String),
      amountMinorUnits: amount,
      categoryId: json['categoryId'] as String,
      title: json['title'] as String,
      note: json['note'] as String? ?? '',
      frequency: RecurrenceFrequency.values.firstWhere(
        (f) => f.name == json['frequency'],
      ),
      interval: interval,
      startDate: startDate,
      endDate: endDate,
      isPaused: json['isPaused'] as bool? ?? false,
      lastPostedDate: dateOnly(DateTime.parse(lastPosted as String)),
    );
  }
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String dateOnlyKey(DateTime value) {
  final date = dateOnly(value);
  return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

bool _isDateOnly(Object? value) =>
    value is String &&
    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
    DateTime.tryParse(value) != null;
