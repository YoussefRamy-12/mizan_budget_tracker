import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';

Map<String, dynamic> legacyBackup(int version) {
  final data = <String, dynamic>{
    'categories': [
      {
        'id': 'savings',
        'name': 'Savings',
        'iconCode': 1,
        'colorValue': 1,
        'monthlyLimit': version == 1 ? 0.0 : 0
      },
    ],
    'transactions': [
      {
        'id': 'tx-1',
        'title': 'Deposit',
        'categoryId': 'savings',
        'amount': version == 1 ? 12.5 : 1250,
        'type': 'expense',
        'date': '2026-12-01T00:00:00.000'
      },
    ],
  };
  if (version >= 3) {
    data['settings'] = {
      'setupCompleted': true,
      'setupStep': 'finish',
      'monthlyIncomeMinor': 100000,
      'currency': 'EGP',
      'plan': null,
      'draft': null,
    };
  }
  if (version >= 4) data['recurringRules'] = [];
  return {
    'version': version,
    'app': 'mizan',
    'exportedAt': '2026-12-01T10:00:00.000',
    'data': data,
  };
}

void main() {
  const category = BudgetCategory.minorUnits(
    id: 'savings',
    name: 'Savings',
    iconCode: 1,
    colorValue: 1,
    monthlyLimitMinorUnits: 0,
  );
  final goal = Goal(
    id: 'goal-1',
    name: 'Emergency fund',
    targetPiastres: 100000,
    categoryId: 'savings',
    createdAt: DateTime(2026, 1, 1),
    targetDate: DateTime(2026, 12, 31),
  );

  test('v5 backup round trip preserves goals and goal-linked transactions', () {
    final tx = MoneyTransaction.minorUnits(
      id: 'tx-1',
      title: 'Deposit',
      categoryId: 'savings',
      amountMinorUnits: 2500,
      type: TxType.expense,
      date: DateTime(2026, 12, 1),
      goalId: goal.id,
    );
    final json = BackupParser.serializeBackup(
      categories: [category],
      transactions: [tx],
      goals: [goal],
    );
    final parsed = BackupParser.parseAndValidate(json);
    expect(parsed.version, 5);
    expect(parsed.goals.single, goal);
    expect(parsed.transactions.single.goalId, goal.id);
  });

  test('v1 through v4 imports remain supported and contain no goals', () {
    for (var version = 1; version <= 4; version++) {
      final parsed = BackupParser.parseAndValidate(
        jsonEncode(legacyBackup(version)),
      );
      expect(parsed.version, version);
      expect(parsed.goals, isEmpty);
      expect(parsed.transactions.single.goalId, isNull);
      if (version == 1) {
        expect(parsed.transactions.single.amountMinorUnits, 1250);
      }
    }
  });

  test('rejects duplicate goal IDs and unknown transaction goal references',
      () {
    final duplicate = {
      'version': 5,
      'app': 'mizan',
      'exportedAt': '2026-12-01T10:00:00.000',
      'data': {
        'categories': [category.toJson()],
        'transactions': [],
        'recurringRules': [],
        'goals': [goal.toJson(), goal.toJson()],
        'settings': {
          'setupCompleted': true,
          'setupStep': 'finish',
          'monthlyIncomeMinor': 0,
          'currency': 'EGP',
          'plan': null,
          'draft': null,
        },
      },
    };
    expect(
      () => BackupParser.parseAndValidate(jsonEncode(duplicate)),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('Duplicate goal ID'),
      )),
    );

    final orphan = MoneyTransaction.minorUnits(
      id: 'orphan',
      title: 'Deposit',
      categoryId: 'savings',
      amountMinorUnits: 100,
      type: TxType.expense,
      date: DateTime(2026, 12, 1),
      goalId: 'missing',
    );
    final invalid = jsonDecode(BackupParser.serializeBackup(
      categories: [category],
      transactions: [orphan],
      goals: [goal],
    )) as Map<String, dynamic>;
    expect(
      () => BackupParser.parseAndValidate(jsonEncode(invalid)),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('unknown goal'),
      )),
    );
  });

  test('rejects non-positive target, over-limit target and invalid dates', () {
    final invalidTargets = [
      goal.copyWith(targetPiastres: 0),
      goal.copyWith(targetPiastres: 9007199254740992),
      goal.copyWith(targetDate: DateTime(2025, 12, 31)),
    ];
    for (final invalidGoal in invalidTargets) {
      final payload = jsonDecode(BackupParser.serializeBackup(
        categories: [category],
        transactions: [],
        goals: [invalidGoal],
      )) as Map<String, dynamic>;
      expect(
        () => BackupParser.parseAndValidate(jsonEncode(payload)),
        throwsA(isA<ValidationFailure>()),
      );
    }
    final longName =
        goal.copyWith(name: 'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx');
    final payload = jsonDecode(BackupParser.serializeBackup(
      categories: [category],
      transactions: [],
      goals: [longName],
    )) as Map<String, dynamic>;
    expect(
      () => BackupParser.parseAndValidate(jsonEncode(payload)),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('goal records are included in the shared 50,000-record import cap', () {
    final goals = List.generate(
        50000,
        (index) => {
              'id': 'g$index',
              'name': 'Goal',
              'targetPiastres': 1,
              'targetDate': null,
              'categoryId': 'savings',
              'createdAt': '2026-01-01',
              'isArchived': false,
            });
    final payload = {
      'version': 5,
      'app': 'mizan',
      'exportedAt': '2026-12-01T10:00:00.000',
      'data': {
        'categories': [category.toJson()],
        'transactions': [],
        'recurringRules': [],
        'goals': goals,
        'settings': {
          'setupCompleted': true,
          'setupStep': 'finish',
          'monthlyIncomeMinor': 0,
          'currency': 'EGP',
          'plan': null,
          'draft': null,
        },
      },
    };
    expect(
      () => BackupParser.parseAndValidate(jsonEncode(payload)),
      throwsA(isA<ValidationFailure>().having(
        (error) => error.message,
        'message',
        contains('too many records'),
      )),
    );
  });
}
