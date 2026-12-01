import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/core/money/money_units.dart';
import 'package:budget_glass/features/transactions/domain/validation/transaction_validator.dart';

void main() {
  Map<String, dynamic> payload({
    List<Map<String, dynamic>>? categories,
    List<Map<String, dynamic>>? transactions,
  }) =>
      {
        'version': 2,
        'app': 'mizan',
        'exportedAt': '2026-11-30T00:00:00.000',
        'data': {
          'categories': categories ??
              [
                {
                  'id': 'food',
                  'name': 'Food',
                  'iconCode': 1,
                  'colorValue': 1,
                  'monthlyLimit': 0
                },
              ],
          'transactions': transactions ?? [],
        },
      };

  Map<String, dynamic> transaction(int amount) => {
        'id': 'tx1',
        'title': 'Test',
        'categoryId': 'food',
        'amount': amount,
        'type': 'expense',
        'date': '2026-11-30T10:00:00.000',
      };

  test('rejects JSON larger than the 10 MiB limit', () {
    final oversized =
        '{}${List<String>.filled(BackupParser.maximumFileSizeBytes, ' ').join()}';
    expect(
      () => BackupParser.parseAndValidate(oversized),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('Maximum supported size is 10 MB'),
      )),
    );
  });

  test('rejects more than 50,000 total records before parsing rows', () {
    final categories = List.generate(
      BackupParser.maximumRecordCount + 1,
      (index) => {
        'id': 'category_$index',
        'name': 'Category $index',
        'monthlyLimit': 0,
      },
    );
    final json = jsonEncode(payload(categories: categories));
    expect(
      () => BackupParser.parseAndValidate(json),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('50,000 records'),
      )),
    );
  });

  test('rejects imported transactions above the existing transaction ceiling',
      () {
    final json = jsonEncode(payload(
      transactions: [
        transaction(TransactionValidator.maximumAmountMinorUnits + 1),
      ],
    ));
    expect(
      () => BackupParser.parseAndValidate(json),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('exceeds the maximum allowed amount'),
      )),
    );
  });

  test('rejects category limits above the safe integer ceiling', () {
    final json = jsonEncode(payload(categories: [
      {
        'id': 'food',
        'name': 'Food',
        'iconCode': 1,
        'colorValue': 1,
        'monthlyLimit': MoneyUnits.maximumSafeMinorUnits + 1,
      },
    ]));
    expect(
      () => BackupParser.parseAndValidate(json),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('maximum supported value'),
      )),
    );
  });

  test('reports malformed JSON as a validation failure', () {
    expect(
      () => BackupParser.parseAndValidate('{not-json'),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        startsWith('Invalid JSON format:'),
      )),
    );
  });
}
