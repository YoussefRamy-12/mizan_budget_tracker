import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../data/services/file_handler.dart';
import '../../domain/entities/backup_data.dart';
import '../../domain/services/backup_parser.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  final storage = ref.watch(budgetStorageDataSourceProvider);
  return BackupService(storage, ref);
});

class BackupService {
  BackupService(this._storage, this._ref);

  final BudgetStorageDataSource _storage;
  final Ref _ref;

  Future<BackupData> getCurrentBackupData() async {
    final state = await _storage.loadState();
    return BackupData(
      version: BackupParser.currentVersion,
      app: BackupParser.appIdentifier,
      exportedAt: DateTime.now(),
      categories: state.categories,
      transactions: state.transactions,
    );
  }

  Future<String> exportBackupJson() async {
    final state = await _storage.loadState();
    return BackupParser.serializeBackup(
      categories: state.categories,
      transactions: state.transactions,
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

  Future<void> restoreBackup(BackupData backup) async {
    final newState = BudgetStoredState(
      categories: backup.categories,
      transactions: backup.transactions,
    );
    await _storage.saveState(newState);

    // Invalidate state providers to trigger reactive reload across entire app
    _ref.invalidate(categoryListNotifierProvider);
    _ref.invalidate(transactionListNotifierProvider);
  }
}

