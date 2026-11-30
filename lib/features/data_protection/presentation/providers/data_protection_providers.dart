import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/presentation/providers/storage_providers.dart';
import '../../data/storage_persistence_status.dart';

const firstLaunchDismissedKey = 'mizan_first_launch_backup_notice_dismissed_v1';
const lastSuccessfulBackupKey = 'mizan_last_successful_backup_export_v1';
const backupReminderSnoozedUntilKey = 'mizan_backup_reminder_snoozed_until_v1';
const storagePersistenceStatusKey = 'mizan_storage_persistence_status_v1';

const backupReminderInterval = Duration(days: 14);
const backupReminderSnoozeDuration = Duration(days: 7);

class DataProtectionState {
  const DataProtectionState({
    required this.firstLaunchDismissed,
    required this.lastBackupAt,
    required this.reminderSnoozedUntil,
    required this.persistenceStatus,
  });

  factory DataProtectionState.fromPreferences(SharedPreferences prefs) {
    final lastBackupRaw = prefs.getString(lastSuccessfulBackupKey);
    final snoozedRaw = prefs.getString(backupReminderSnoozedUntilKey);

    return DataProtectionState(
      firstLaunchDismissed: prefs.getBool(firstLaunchDismissedKey) ?? false,
      lastBackupAt:
          lastBackupRaw == null ? null : DateTime.tryParse(lastBackupRaw),
      reminderSnoozedUntil:
          snoozedRaw == null ? null : DateTime.tryParse(snoozedRaw),
      persistenceStatus: StoragePersistenceStatus.fromName(
        prefs.getString(storagePersistenceStatusKey),
      ),
    );
  }

  final bool firstLaunchDismissed;
  final DateTime? lastBackupAt;
  final DateTime? reminderSnoozedUntil;
  final StoragePersistenceStatus persistenceStatus;

  bool shouldShowBackupReminder({
    required int transactionCount,
    required DateTime now,
  }) {
    final snoozedUntil = reminderSnoozedUntil;
    if (snoozedUntil != null && now.isBefore(snoozedUntil)) {
      return false;
    }

    final lastBackup = lastBackupAt;
    if (lastBackup == null) return transactionCount > 0;

    return now.difference(lastBackup) > backupReminderInterval;
  }
}

class DataProtectionController extends StateNotifier<DataProtectionState> {
  DataProtectionController(this._prefs)
      : super(DataProtectionState.fromPreferences(_prefs));

  final SharedPreferences _prefs;

  Future<void> dismissFirstLaunchBanner() async {
    final saved = await _prefs.setBool(firstLaunchDismissedKey, true);
    if (saved) {
      state = DataProtectionState(
        firstLaunchDismissed: true,
        lastBackupAt: state.lastBackupAt,
        reminderSnoozedUntil: state.reminderSnoozedUntil,
        persistenceStatus: state.persistenceStatus,
      );
    }
  }

  Future<void> recordSuccessfulBackupExport({DateTime? at}) async {
    final timestamp = at ?? DateTime.now();
    final saved = await _prefs.setString(
      lastSuccessfulBackupKey,
      timestamp.toIso8601String(),
    );
    if (saved) {
      state = DataProtectionState(
        firstLaunchDismissed: state.firstLaunchDismissed,
        lastBackupAt: timestamp,
        reminderSnoozedUntil: state.reminderSnoozedUntil,
        persistenceStatus: state.persistenceStatus,
      );
    }
  }

  Future<void> snoozeBackupReminder({DateTime? now}) async {
    final snoozedUntil =
        (now ?? DateTime.now()).add(backupReminderSnoozeDuration);
    final saved = await _prefs.setString(
      backupReminderSnoozedUntilKey,
      snoozedUntil.toIso8601String(),
    );
    if (saved) {
      state = DataProtectionState(
        firstLaunchDismissed: state.firstLaunchDismissed,
        lastBackupAt: state.lastBackupAt,
        reminderSnoozedUntil: snoozedUntil,
        persistenceStatus: state.persistenceStatus,
      );
    }
  }
}

final dataProtectionControllerProvider =
    StateNotifierProvider<DataProtectionController, DataProtectionState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return DataProtectionController(prefs);
});
