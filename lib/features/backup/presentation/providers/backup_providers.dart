import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../data_protection/presentation/providers/data_protection_providers.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../../recurring/presentation/providers/recurring_providers.dart';
import '../../../goals/presentation/providers/goal_providers.dart';
import '../../data/services/file_handler.dart';
import '../../domain/entities/backup_data.dart';
import '../../domain/services/backup_parser.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  final storage = ref.watch(budgetStorageDataSourceProvider);
  return BackupService(storage, ref);
});

final restoreSnapshotExistsProvider = FutureProvider<bool>((ref) {
  return ref.read(backupServiceProvider).hasRestoreSnapshot();
});

class BackupService {
  BackupService(this._storage, this._ref);

  static const String restoreSnapshotKey = 'mizan_pre_restore_snapshot';
  static const String pendingRestoreConfirmationSnapshotKey =
      'mizan_pre_restore_confirmation_snapshot';

  final BudgetStorageDataSource _storage;
  final Ref _ref;

  SharedPreferences get _preferences => _ref.read(sharedPreferencesProvider);

  Future<BackupData> getCurrentBackupData() async {
    final state = await _storage.loadState();
    return BackupData(
      version: BackupParser.currentVersion,
      app: BackupParser.appIdentifier,
      exportedAt: DateTime.now(),
      categories: state.categories,
      transactions: state.transactions,
      recurringRules: state.recurringRules,
      goals: state.goals,
      settings: state.settings,
    );
  }

  Future<String> exportBackupJson() async {
    final state = await _storage.loadState();
    return BackupParser.serializeBackup(
      categories: state.categories,
      transactions: state.transactions,
      recurringRules: state.recurringRules,
      goals: state.goals,
      settings: state.settings,
    );
  }

  Future<void> downloadBackupFile() async {
    final json = await exportBackupJson();
    final dateStr = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
    final fileName = 'mizan_backup_$dateStr.json';
    await FileHandler.downloadJson(fileName: fileName, content: json);
  }

  BackupData validateBackupString(String jsonContent) {
    return BackupParser.parseAndValidate(jsonContent);
  }

  Future<bool> hasRestoreSnapshot() async {
    await _preferences.reload();
    return _preferences.getString(restoreSnapshotKey) != null;
  }

  /// Saves a snapshot before showing the extra confirmation for legacy files.
  /// The regular restore path writes the final undo snapshot again immediately
  /// before applying the imported state.
  Future<({int recurringRuleCount, int goalCount})>
      savePreRestoreConfirmationSnapshot(BackupData incomingBackup) async {
    final state = await _storage.loadState();
    final snapshotJson = BackupParser.serializeBackup(
      categories: state.categories,
      transactions: state.transactions,
      recurringRules: state.recurringRules,
      goals: state.goals,
      settings: state.settings,
    );

    try {
      await _preferences.reload();
      final saved = await _preferences.setString(
        pendingRestoreConfirmationSnapshotKey,
        snapshotJson,
      );
      if (!saved) {
        throw const StorageFailure(
          'Could not save a safety snapshot. No data was changed.',
        );
      }
    } catch (error) {
      if (error is StorageFailure) rethrow;
      throw StorageFailure(
        'Could not save a safety snapshot. No data was changed. '
        'Details: $error',
      );
    }

    final incomingRuleIds =
        incomingBackup.recurringRules.map((r) => r.id).toSet();
    final incomingGoalIds = incomingBackup.goals.map((g) => g.id).toSet();
    return (
      recurringRuleCount: state.recurringRules
          .where((rule) => !incomingRuleIds.contains(rule.id))
          .length,
      goalCount: state.goals
          .where((goal) => !incomingGoalIds.contains(goal.id))
          .length,
    );
  }

  Future<void> discardPreRestoreConfirmationSnapshot() async {
    await _preferences.reload();
    await _preferences.remove(pendingRestoreConfirmationSnapshotKey);
  }

  Future<void> restoreBackup(BackupData backup) async {
    // Read the latest persisted state, not potentially stale provider state.
    final previousState = await _storage.loadState();
    final snapshotJson = BackupParser.serializeBackup(
      categories: previousState.categories,
      transactions: previousState.transactions,
      recurringRules: previousState.recurringRules,
      goals: previousState.goals,
      settings: previousState.settings,
    );

    try {
      await _preferences.reload();
      final snapshotSaved = await _preferences.setString(
        restoreSnapshotKey,
        snapshotJson,
      );
      if (!snapshotSaved) {
        throw const StorageFailure(
          'Could not save a recovery snapshot. No data was changed.',
        );
      }
    } catch (snapshotError) {
      if (snapshotError is StorageFailure) rethrow;
      throw StorageFailure(
        'Could not save a recovery snapshot. No data was changed. '
        'Details: $snapshotError',
      );
    }

    final restoredSettings = <String, dynamic>{
      ...backup.settings,
      'setupCompleted': true,
      'setupStep': 'finish',
      'currency': 'EGP',
      'draft': null,
    };
    final newState = BudgetStoredState(
      categories: backup.categories,
      transactions: backup.transactions,
      recurringRules: backup.recurringRules,
      goals: backup.goals,
      settings: restoredSettings,
    );

    try {
      await _storage.saveState(newState);
      _invalidateDataProviders();
    } catch (restoreError) {
      try {
        await _storage.saveState(previousState);
        _invalidateDataProviders();
        _ref.invalidate(restoreSnapshotExistsProvider);
      } catch (rollbackError) {
        _ref.invalidate(restoreSnapshotExistsProvider);
        throw StorageFailure(
          'Restore failed and automatic recovery could not be completed. '
          'Your pre-restore snapshot is still available. '
          'Restore error: $restoreError. Rollback error: $rollbackError',
        );
      }
      throw StorageFailure(
        'Restore failed. Your previous data was restored automatically. '
        'Details: $restoreError',
      );
    }

    await _preferences.remove(pendingRestoreConfirmationSnapshotKey);
    await _syncBackupTimestamp(restoredSettings);
    _ref.invalidate(restoreSnapshotExistsProvider);
  }

  Future<void> undoLastRestore() async {
    await _preferences.reload();
    final snapshotJson = _preferences.getString(restoreSnapshotKey);
    if (snapshotJson == null) {
      throw const StorageFailure('There is no restore to undo.');
    }

    final snapshot = BackupParser.parseAndValidate(
      snapshotJson,
      enforceImportLimits: false,
    );
    final previousState = BudgetStoredState(
      categories: snapshot.categories,
      transactions: snapshot.transactions,
      recurringRules: snapshot.recurringRules,
      goals: snapshot.goals,
      settings: snapshot.settings,
    );

    // Keep the snapshot until the restored state is fully persisted.
    await _storage.saveState(previousState);
    _invalidateDataProviders();
    final removed = await _preferences.remove(restoreSnapshotKey);
    if (!removed) {
      throw const StorageFailure(
        'Your previous data was restored, but the recovery snapshot could not be cleared.',
      );
    }

    await _syncBackupTimestamp(previousState.settings);
    _ref.invalidate(restoreSnapshotExistsProvider);
  }

  Future<void> _syncBackupTimestamp(Map<String, dynamic> settings) async {
    final raw = settings['lastBackupExportedAt'];
    if (raw is String) {
      await _preferences.setString(lastSuccessfulBackupKey, raw);
    } else {
      await _preferences.remove(lastSuccessfulBackupKey);
    }
    _ref.invalidate(dataProtectionControllerProvider);
  }

  void _invalidateDataProviders() {
    notifyAllLocalBudgetDataChanged(_ref);
    _ref.invalidate(categoryListNotifierProvider);
    _ref.invalidate(transactionListNotifierProvider);
    _ref.invalidate(recurringRulesProvider);
    _ref.invalidate(allGoalProgressProvider);
  }
}
