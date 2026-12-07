import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/core/errors/failures.dart';
import 'package:budget_glass/features/backup/domain/entities/backup_data.dart';
import 'package:budget_glass/features/backup/presentation/providers/backup_providers.dart';
import 'package:budget_glass/features/recurring/domain/entities/recurring_rule.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late _MemoryBudgetStorage storage;
  late ProviderContainer container;
  late BackupService service;

  final originalState = BudgetStoredState(
    categories: const [
      BudgetCategory.minorUnits(
        id: 'food',
        name: 'Food',
        iconCode: 1,
        colorValue: 1,
        monthlyLimitMinorUnits: 50000,
      ),
    ],
    transactions: [
      MoneyTransaction.minorUnits(
        id: 'old_tx',
        title: 'Old transaction',
        categoryId: 'food',
        amountMinorUnits: 1200,
        type: TxType.expense,
        date: DateTime(2026, 11, 1),
      ),
    ],
  );

  final importedBackup = BackupData(
    version: 2,
    app: 'mizan',
    exportedAt: DateTime(2026, 11, 30),
    categories: const [
      BudgetCategory.minorUnits(
        id: 'travel',
        name: 'Travel',
        iconCode: 2,
        colorValue: 2,
        monthlyLimitMinorUnits: 90000,
      ),
    ],
    transactions: [
      MoneyTransaction.minorUnits(
        id: 'new_tx',
        title: 'New transaction',
        categoryId: 'travel',
        amountMinorUnits: 3400,
        type: TxType.expense,
        date: DateTime(2026, 11, 20),
      ),
    ],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    storage = _MemoryBudgetStorage(originalState);
    container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      budgetStorageDataSourceProvider.overrideWithValue(storage),
    ]);
    service = container.read(backupServiceProvider);
  });

  tearDown(() => container.dispose());

  test('saves the current state snapshot before applying an import', () async {
    storage.beforeSave = () {
      expect(
        preferences.getString(BackupService.restoreSnapshotKey),
        isNotNull,
        reason: 'Snapshot must be durable before the first state overwrite.',
      );
    };
    await service.restoreBackup(importedBackup);

    final snapshotJson =
        preferences.getString(BackupService.restoreSnapshotKey);
    expect(snapshotJson, isNotNull);
    final snapshot = service.validateBackupString(snapshotJson!);
    expect(snapshot.categories, originalState.categories);
    expect(snapshot.transactions, originalState.transactions);
    expect(storage.state.categories, importedBackup.categories);
    expect(storage.state.transactions, importedBackup.transactions);
  });

  test('pre-confirmation safety snapshot includes current recurring rules',
      () async {
    final recurringState = originalState.copyWith(recurringRules: [
      RecurringRule(
        id: 'rent-rule',
        type: TxType.expense,
        amountMinorUnits: 500000,
        categoryId: 'food',
        title: 'Rent',
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 12, 1),
        lastPostedDate: DateTime(2026, 11, 30),
      ),
    ]);
    await storage.saveState(recurringState);

    final counts =
        await service.savePreRestoreConfirmationSnapshot(importedBackup);
    expect(counts.recurringRuleCount, 1);
    expect(counts.goalCount, 0);

    final json = preferences.getString(
      BackupService.pendingRestoreConfirmationSnapshotKey,
    );
    expect(json, isNotNull);
    final snapshot = service.validateBackupString(json!);
    expect(snapshot.recurringRules.single.id, 'rent-rule');
    expect(snapshot.categories, recurringState.categories);
    expect(snapshot.transactions, recurringState.transactions);
  });

  test('automatically rolls back a partially failed restore', () async {
    storage.failNextSaveAfterWriting = true;

    await expectLater(
      service.restoreBackup(importedBackup),
      throwsA(isA<StorageFailure>().having(
        (error) => error.message,
        'message',
        contains('restored automatically'),
      )),
    );

    expect(storage.state.categories, originalState.categories);
    expect(storage.state.transactions, originalState.transactions);
    expect(
      preferences.getString(BackupService.restoreSnapshotKey),
      isNotNull,
      reason: 'The recovery snapshot must remain available after rollback.',
    );
  });

  test('undo restores the pre-import state and consumes the snapshot',
      () async {
    await service.restoreBackup(importedBackup);
    expect(await service.hasRestoreSnapshot(), isTrue);

    await service.undoLastRestore();

    expect(storage.state.categories, originalState.categories);
    expect(storage.state.transactions, originalState.transactions);
    expect(await service.hasRestoreSnapshot(), isFalse);
    expect(
      preferences.getString(BackupService.restoreSnapshotKey),
      isNull,
    );
  });
}

class _MemoryBudgetStorage implements BudgetStorageDataSource {
  _MemoryBudgetStorage(this.state);

  BudgetStoredState state;
  bool failNextSaveAfterWriting = false;
  void Function()? beforeSave;

  @override
  Future<BudgetStoredState> loadState() async => state;

  @override
  Future<void> saveState(BudgetStoredState newState) async {
    beforeSave?.call();
    state = newState;
    if (failNextSaveAfterWriting) {
      failNextSaveAfterWriting = false;
      throw StateError('Simulated failure after a partial write');
    }
  }
}
