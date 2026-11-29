import 'package:flutter/foundation.dart';
import '../../../../core/money/money_units.dart';
import 'tx_type.dart';

@immutable
class MoneyTransaction {
  MoneyTransaction(
      {required this.id,
      required this.title,
      required this.categoryId,
      required double amount,
      required this.type,
      required this.date,
      this.note = ''})
      : amountMinorUnits = MoneyUnits.fromEgp(amount);
  const MoneyTransaction.minorUnits(
      {required this.id,
      required this.title,
      required this.categoryId,
      required this.amountMinorUnits,
      required this.type,
      required this.date,
      this.note = ''});
  final String id;
  final String title;
  final String categoryId;
  final int amountMinorUnits;
  double get amount => amountMinorUnits / MoneyUnits.piastresPerPound;
  final TxType type;
  final DateTime date;
  final String note;

  MoneyTransaction copyWith(
          {String? id,
          String? title,
          String? categoryId,
          double? amount,
          int? amountMinorUnits,
          TxType? type,
          DateTime? date,
          String? note}) =>
      MoneyTransaction.minorUnits(
          id: id ?? this.id,
          title: title ?? this.title,
          categoryId: categoryId ?? this.categoryId,
          amountMinorUnits: amountMinorUnits ??
              (amount == null
                  ? this.amountMinorUnits
                  : MoneyUnits.fromEgp(amount)),
          type: type ?? this.type,
          date: date ?? this.date,
          note: note ?? this.note);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'categoryId': categoryId,
        'amount': amountMinorUnits,
        'type': type.name,
        'date': date.toIso8601String(),
        'note': note
      };

  factory MoneyTransaction.fromJson(Map<String, dynamic> json) {
    final amount = json['amount'];
    if (amount is! int) {
      throw const FormatException(
          'Schema v2 transaction amount must be integer piastres');
    }
    return MoneyTransaction.minorUnits(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        categoryId: json['categoryId'] as String? ?? 'other',
        amountMinorUnits: amount,
        type: TxType.fromString(json['type'] as String?),
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        note: json['note'] as String? ?? '');
  }
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoneyTransaction &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          categoryId == other.categoryId &&
          amountMinorUnits == other.amountMinorUnits &&
          type == other.type &&
          date == other.date &&
          note == other.note;
  @override
  int get hashCode =>
      Object.hash(id, title, categoryId, amountMinorUnits, type, date, note);
}
