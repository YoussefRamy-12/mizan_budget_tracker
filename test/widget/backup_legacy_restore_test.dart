import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/features/backup/domain/services/backup_parser.dart';
import 'package:budget_glass/features/backup/presentation/dialogs/backup_dialog.dart';
import 'package:budget_glass/features/backup/presentation/providers/backup_providers.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/goals/domain/entities/goal.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const originalCategory = BudgetCategory.minorUnits(
    id: 'food',
    name: 'Food',
    iconCode: 1,
    colorValue: 1,
    monthlyLimitMinorUnits: 50000,
  );
  final originalRule = RecurringRule(
    id: 'rent-rule',
    type: TxType.expense,
    amountMinorUnits: 500000,
    categoryId: 'food',
    title: 'Rent',
    frequency: RecurrenceFrequency.monthly,
    startDate: DateTime(2026, 12, 1),
    lastPostedDate: DateTime(2026, 11, 30),
  );
  final originalGoal = Goal(
    id: 'goal-current',
    name: 'Emergency fund',
    targetPiastres: 100000,
    categoryId: 'food',
    createdAt: DateTime(2026, 1, 1),
  );
  final originalTransaction = MoneyTransaction.minorUnits(
    id: 'existing-transaction',
    title: 'Existing expense',
    categoryId: 'food',
    amountMinorUnits: 1250,
    type: TxType.expense,
    date: DateTime(2026, 12, 1),
  );

  const legacyBackup = '''
{
  "version": 3,
  "app": "mizan",
  "exportedAt": "2026-11-30T10:00:00.000",
  "data": {
    "categories": [
      {
        "id": "legacy-food",
        "name": "Legacy Food",
        "iconCode": 2,
        "colorValue": 2,
        "monthlyLimit": 100000
      }
    ],
    "transactions": [],
    "settings": {
      "setupCompleted": true,
      "setupStep": "finish",
      "monthlyIncomeMinor": 1000000,
      "currency": "EGP",
      "plan": null,
      "draft": null
    }
  }
}
''';

  Future<({SharedPreferences prefs, SharedPreferencesBudgetDataSource storage})>
      prepare() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesBudgetDataSource(prefs);
    final empty = await storage.loadState();
    await storage.saveState(empty.copyWith(
      categories: const [originalCategory],
      transactions: [originalTransaction],
      recurringRules: [originalRule],
      goals: const [originalGoal],
      settings: const {
        'setupCompleted': true,
        'setupStep': 'finish',
        'monthlyIncomeMinor': 2500000,
        'currency': 'EGP',
        'plan': null,
        'draft': null,
      },
    ));
    return (prefs: prefs, storage: storage);
  }

  Future<void> openRestoreTab(WidgetTester tester) async {
    await tester.tap(find.text('Open backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore Backup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, legacyBackup);
    await tester.ensureVisible(find.text('Validate & Preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Validate & Preview'));
    await tester.pumpAndSettle();
    expect(find.text('Valid Backup Verified'), findsOneWidget);
  }

  testWidgets(
      'legacy restore warns, snapshots, and clears rules only on confirm',
      (tester) async {
    final setup = await prepare();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(setup.prefs),
          budgetStorageDataSourceProvider.overrideWithValue(setup.storage),
          storageChangesProvider.overrideWith(
            (ref) => const Stream<int>.empty(),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => BackupDialog.show(context),
                child: const Text('Open backup'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openRestoreTab(tester);

    await tester.tap(find.text('Confirm Restore'));
    // The parent dialog intentionally shows a progress spinner behind the
    // nested confirmation; pump frames without waiting for all animations.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Restore legacy backup?'), findsOneWidget);
    expect(find.textContaining('1 recurring rule'), findsOneWidget);
    expect(find.textContaining('1 goal'), findsOneWidget);
    expect(
      setup.prefs.getString(
        BackupService.pendingRestoreConfirmationSnapshotKey,
      ),
      isNotNull,
      reason: 'The safety snapshot must exist before the confirmation appears.',
    );

    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();

    final restored = await setup.storage.loadState();
    expect(restored.recurringRules, isEmpty);
    expect(restored.goals, isEmpty);
    expect(restored.categories.single.id, 'legacy-food');
    expect(
      setup.prefs
          .getString(BackupService.pendingRestoreConfirmationSnapshotKey),
      isNull,
    );

    final undoSnapshot =
        setup.prefs.getString(BackupService.restoreSnapshotKey);
    expect(undoSnapshot, isNotNull);
    final parsedSnapshot = BackupParser.parseAndValidate(undoSnapshot!);
    expect(parsedSnapshot.recurringRules.single.id, originalRule.id);
    expect(parsedSnapshot.transactions.single.id, originalTransaction.id);
    expect(parsedSnapshot.goals.single.id, originalGoal.id);
  });

  testWidgets('canceling legacy restore leaves all current data unchanged',
      (tester) async {
    final setup = await prepare();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(setup.prefs),
          budgetStorageDataSourceProvider.overrideWithValue(setup.storage),
          storageChangesProvider.overrideWith(
            (ref) => const Stream<int>.empty(),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => BackupDialog.show(context),
                child: const Text('Open backup'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openRestoreTab(tester);

    await tester.tap(find.text('Confirm Restore'));
    // The parent dialog intentionally shows a progress spinner behind the
    // nested confirmation; pump frames without waiting for all animations.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Restore legacy backup?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final unchanged = await setup.storage.loadState();
    expect(unchanged.categories.single.id, originalCategory.id);
    expect(unchanged.transactions.single.id, originalTransaction.id);
    expect(unchanged.recurringRules.single.id, originalRule.id);
    expect(unchanged.goals.single.id, originalGoal.id);
    expect(
      setup.prefs.getString(BackupService.restoreSnapshotKey),
      isNull,
      reason:
          'Cancel must not create an undo snapshot for a restore that did not happen.',
    );
    expect(
      setup.prefs
          .getString(BackupService.pendingRestoreConfirmationSnapshotKey),
      isNull,
      reason: 'The temporary confirmation snapshot is discarded on cancel.',
    );
  });
}
