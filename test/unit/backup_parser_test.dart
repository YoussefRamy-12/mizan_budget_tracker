import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';

void main() {
  group('BackupParser', () {
    final testCategory = BudgetCategory(
      id: 'cat_groceries',
      name: 'Groceries',
      iconCode: 12345,
      colorValue: 4280000000,
      monthlyLimit: 2500,
    );

    final testTx = MoneyTransaction(
      id: 'tx_coffee',
      title: 'Latte',
      categoryId: 'cat_groceries',
      amount: 75.5,
      type: TxType.expense,
      date: DateTime(2026, 10, 25, 10, 30),
      note: 'Morning coffee',
    );

    test('serializeBackup produces valid versioned JSON', () {
      final jsonStr = BackupParser.serializeBackup(
        categories: [testCategory],
        transactions: [testTx],
      );

      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded['version'], 4);
      expect(decoded['app'], 'mizan');
      expect(decoded.containsKey('exportedAt'), isTrue);
      expect(decoded.containsKey('data'), isTrue);

      final data = decoded['data'] as Map<String, dynamic>;
      expect(data['categories'], hasLength(1));
      expect(data['transactions'], hasLength(1));
      expect(data['categories'][0]['id'], 'cat_groceries');
      expect(data['transactions'][0]['id'], 'tx_coffee');
    });

    test('parseAndValidate parses valid versioned backup and preserves IDs',
        () {
      final jsonStr = BackupParser.serializeBackup(
        categories: [testCategory],
        transactions: [testTx],
      );

      final backup = BackupParser.parseAndValidate(jsonStr);
      expect(backup.version, 4);
      expect(backup.app, 'mizan');
      expect(backup.categories.length, 1);
      expect(backup.transactions.length, 1);

      final parsedCat = backup.categories.first;
      expect(parsedCat.id, testCategory.id);
      expect(parsedCat.name, testCategory.name);
      expect(parsedCat.monthlyLimit, testCategory.monthlyLimit);

      final parsedTx = backup.transactions.first;
      expect(parsedTx.id, testTx.id);
      expect(parsedTx.title, testTx.title);
      expect(parsedTx.amount, testTx.amount);
      expect(parsedTx.categoryId, testTx.categoryId);
      expect(parsedTx.type, testTx.type);
    });

    test('v4 backup round-trips recurring rules with date-only fields', () {
      final rule = RecurringRule(
        id: 'rent-rule',
        type: TxType.expense,
        amountMinorUnits: 125000,
        categoryId: testCategory.id,
        title: 'Rent',
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 1, 31, 15),
        lastPostedDate: DateTime(2026, 1, 30, 9),
      );
      final jsonStr = BackupParser.serializeBackup(
        categories: [testCategory],
        transactions: [testTx],
        recurringRules: [rule],
      );

      final payload = jsonDecode(jsonStr) as Map<String, dynamic>;
      final data = payload['data'] as Map<String, dynamic>;
      expect(data['recurringRules'][0]['startDate'], '2026-01-31');
      expect(data['recurringRules'][0]['lastPostedDate'], '2026-01-30');

      final backup = BackupParser.parseAndValidate(jsonStr);
      expect(backup.recurringRules, hasLength(1));
      expect(backup.recurringRules.single.id, 'rent-rule');
      expect(backup.recurringRules.single.amountMinorUnits, 125000);
    });

    test('parseAndValidate supports legacy unversioned storage payload', () {
      final legacyPayload = jsonEncode({
        'categories': [
          {
            'id': 'cat_groceries',
            'name': 'Groceries',
            'iconCode': 12345,
            'colorValue': 4280000000,
            'monthlyLimit': 2500.0
          }
        ],
        'transactions': [
          {
            'id': 'tx_coffee',
            'title': 'Latte',
            'categoryId': 'cat_groceries',
            'amount': 75.5,
            'type': 'expense',
            'date': '2026-10-25T10:30:00.000',
            'note': 'Morning coffee'
          }
        ],
      });

      final backup = BackupParser.parseAndValidate(legacyPayload);
      expect(backup.version, 1);
      expect(backup.categories.length, 1);
      expect(backup.transactions.length, 1);
      expect(backup.categories.first.id, 'cat_groceries');
    });

    test('parseAndValidate rejects empty or malformed JSON', () {
      expect(
        () => BackupParser.parseAndValidate(''),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => BackupParser.parseAndValidate('{invalid json}'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => BackupParser.parseAndValidate('["not", "a", "map"]'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('parseAndValidate rejects unsupported backup versions', () {
      final futureVersionJson = jsonEncode({
        'version': 99,
        'app': 'mizan',
        'data': {
          'categories': [],
          'transactions': [],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(futureVersionJson),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('Unsupported backup version: 99'),
        )),
      );
    });

    test('parseAndValidate rejects invalid categories', () {
      final missingCatId = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [
            {'name': 'No ID category', 'monthlyLimit': 100}
          ],
          'transactions': [],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(missingCatId),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('missing a valid non-empty "id"'),
        )),
      );

      final negativeLimit = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [
            {'id': 'cat1', 'name': 'Food', 'monthlyLimit': -500}
          ],
          'transactions': [],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(negativeLimit),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('negative "monthlyLimit"'),
        )),
      );
    });

    test('parseAndValidate rejects invalid transactions', () {
      final invalidAmount = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [
            {
              'id': 'food',
              'name': 'Food',
              'iconCode': 1,
              'colorValue': 1,
              'monthlyLimit': 10000,
            }
          ],
          'transactions': [
            {
              'id': 'tx_bad',
              'title': 'Test',
              'categoryId': 'food',
              'amount': -100,
              'type': 'expense',
              'date': '2026-10-20T10:00:00.000',
            }
          ],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(invalidAmount),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('invalid amount'),
        )),
      );

      final invalidType = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [
            {
              'id': 'food',
              'name': 'Food',
              'iconCode': 1,
              'colorValue': 1,
              'monthlyLimit': 10000,
            }
          ],
          'transactions': [
            {
              'id': 'tx_bad',
              'title': 'Test',
              'categoryId': 'food',
              'amount': 100,
              'type': 'unsupported_type',
              'date': '2026-10-20T10:00:00.000',
            }
          ],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(invalidType),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('invalid type'),
        )),
      );
    });

    test('rejects duplicate category IDs', () {
      final payload = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [testCategory.toJson(), testCategory.toJson()],
          'transactions': [],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(payload),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('Duplicate category ID "cat_groceries"'),
        )),
      );
    });

    test('rejects duplicate transaction IDs', () {
      final payload = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [testCategory.toJson()],
          'transactions': [testTx.toJson(), testTx.toJson()],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(payload),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('Duplicate transaction ID "tx_coffee"'),
        )),
      );
    });

    test('rejects expense transactions with unknown category IDs', () {
      final orphanedTransaction = testTx.copyWith(
        categoryId: 'category_that_does_not_exist',
      );
      final payload = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [testCategory.toJson()],
          'transactions': [orphanedTransaction.toJson()],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(payload),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('references unknown category'),
        )),
      );
    });

    test('accepts income transactions using the reserved income category', () {
      final income = MoneyTransaction(
        id: 'tx_salary',
        title: 'Salary',
        categoryId: 'income',
        amount: 10000,
        type: TxType.income,
        date: DateTime(2026, 10, 1),
      );
      final payload = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [testCategory.toJson()],
          'transactions': [income.toJson()],
        },
      });

      final backup = BackupParser.parseAndValidate(payload);
      expect(backup.transactions.single.id, 'tx_salary');
      expect(backup.transactions.single.categoryId, 'income');
      expect(backup.transactions.single.type, TxType.income);
    });

    test('rejects income transactions that do not use the reserved category',
        () {
      final invalidIncome = MoneyTransaction(
        id: 'tx_salary',
        title: 'Salary',
        categoryId: 'cat_groceries',
        amount: 10000,
        type: TxType.income,
        date: DateTime(2026, 10, 1),
      );
      final payload = jsonEncode({
        'version': 1,
        'app': 'mizan',
        'data': {
          'categories': [testCategory.toJson()],
          'transactions': [invalidIncome.toJson()],
        },
      });

      expect(
        () => BackupParser.parseAndValidate(payload),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('must use the "income" category'),
        )),
      );
    });
  });
}
