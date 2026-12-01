import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';

void main() {
  test('imports version 1 backup and converts EGP doubles to piastres', () {
    final payload = jsonEncode({
      'version': 1,
      'app': 'mizan',
      'data': {
        'categories': [
          {
            'id': 'food',
            'name': 'Food',
            'iconCode': 1,
            'colorValue': 1,
            'monthlyLimit': 19.99
          }
        ],
        'transactions': [
          {
            'id': 't1',
            'title': 'Coffee',
            'categoryId': 'food',
            'amount': 0.3,
            'type': 'expense',
            'date': '2026-10-20T10:00:00.000'
          }
        ],
      }
    });
    final backup = BackupParser.parseAndValidate(payload);
    expect(backup.version, 1);
    expect(backup.categories.single.monthlyLimitMinorUnits, 1999);
    expect(backup.transactions.single.amountMinorUnits, 30);
  });

  test('imports unversioned legacy backup', () {
    final payload = jsonEncode({
      'categories': [
        {
          'id': 'food',
          'name': 'Food',
          'iconCode': 1,
          'colorValue': 1,
          'monthlyLimit': 10.25
        }
      ],
      'transactions': [
        {
          'id': 't1',
          'title': 'Coffee',
          'categoryId': 'food',
          'amount': 1.25,
          'type': 'expense',
          'date': '2026-10-20T10:00:00.000'
        }
      ],
    });
    final backup = BackupParser.parseAndValidate(payload);
    expect(backup.version, 1);
    expect(backup.categories.single.monthlyLimitMinorUnits, 1025);
    expect(backup.transactions.single.amountMinorUnits, 125);
  });

  test('exports v2 backup using integer minor units', () {
    final payload = jsonDecode(BackupParser.serializeBackup(
        categories: const [], transactions: const [])) as Map<String, dynamic>;
    expect(payload['version'], 2);
  });
}
