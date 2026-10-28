import 'package:flutter/foundation.dart';
import 'tx_type.dart';

@immutable
class MoneyTransaction {
  const MoneyTransaction({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.amount,
    required this.type,
    required this.date,
    this.note = '',
  });

  final String id;
  final String title;
  final String categoryId;
  final double amount;
  final TxType type;
  final DateTime date;
  final String note;

  MoneyTransaction copyWith({
    String? id,
    String? title,
    String? categoryId,
    double? amount,
    TxType? type,
    DateTime? date,
    String? note,
  }) {
    return MoneyTransaction(
      id: id ?? this.id,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      date: date ?? this.date,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'categoryId': categoryId,
        'amount': amount,
        'type': type.name,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory MoneyTransaction.fromJson(Map<String, dynamic> json) {
    return MoneyTransaction(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? 'other',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      type: TxType.fromString(json['type'] as String?),
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      note: json['note'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoneyTransaction &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          categoryId == other.categoryId &&
          amount == other.amount &&
          type == other.type &&
          date == other.date &&
          note == other.note;

  @override
  int get hashCode =>
      Object.hash(id, title, categoryId, amount, type, date, note);
}
