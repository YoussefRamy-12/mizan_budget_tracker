import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/data/data_sources/budget_storage_data_source.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../data/storage_persistence_status.dart';

const firstLaunchDismissedKey = 'mizan_first_launch_backup_notice_dismissed_v1';
const lastSuccessfulBackupKey = 'mizan_last_successful_backup_export_v1';
const backupReminderSnoozedUntilKey = 'mizan_backup_reminder_snoozed_until_v1';
const storagePersistenceStatusKey = 'mizan_storage_persistence_status_v1';

const backupReminderInterval = Duration(days: 30);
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
    if (transactionCount <= 0) return false;
    final snoozedUntil = reminderSnoozedUntil;
    if (snoozedUntil != null && now.isBefore(snoozedUntil)) return false;
    final lastBackup = lastBackupAt;
    if (lastBackup == null) return true;
    return now.difference(lastBackup) > backupReminderInterval;
  }
}

class DataProtectionController extends StateNotifier<DataProtectionState> {
  DataProtectionController(this._prefs, this._storage)
      : super(DataProtectionState.fromPreferences(_prefs)) {
    unawaited(_hydrateLastBackupFromSettings());
  }

  final SharedPreferences _prefs;
  final BudgetStorageDataSource _storage;

  void _update({
    bool? firstLaunchDismissed,
    DateTime? lastBackupAt,
    bool clearLastBackupAt = false,
    DateTime? reminderSnoozedUntil,
  }) {
    state = DataProtectionState(
      firstLaunchDismissed:
          firstLaunchDismissed ?? state.firstLaunchDismissed,
      lastBackupAt:
          clearLastBackupAt ? null : lastBackupAt ?? state.lastBackupAt,
      reminderSnoozedUntil:
          reminderSnoozedUntil ?? state.reminderSnoozedUntil,
      persistenceStatus: state.persistenceStatus,
    );
  }

  Future<void> _hydrateLastBackupFromSettings() async {
    try {
      final storedState = await _storage.loadState();
      final raw = storedState.settings['lastBackupExportedAt'];
      final fromSettings = raw is String ? DateTime.tryParse(raw) : null;
      if (fromSettings != null) {
        if (state.lastBackupAt == null ||
            fromSettings.isAfter(state.lastBackupAt!)) {
          _update(lastBackupAt: fromSettings);
        }
        await _prefs.setString(
          lastSuccessfulBackupKey,
          fromSettings.toIso8601String(),
        );
        return;
      }

      final legacyTimestamp = state.lastBackupAt;
      if (legacyTimestamp != null) {
        await _storage.saveState(
          storedState.copyWith(
            settings: {
              ...storedState.settings,
              'lastBackupExportedAt': legacyTimestamp.toIso8601String(),
            },
          ),
        );
      } else {
        _update(clearLastBackupAt: true);
      }
    } catch (_) {
      // Retain the last known preference value if storage is temporarily unavailable.
    }
  }

  Future<void> refreshFromSettings() async {
    final storedState = await _storage.loadState();
    final raw = storedState.settings['lastBackupExportedAt'];
    final timestamp = raw is String ? DateTime.tryParse(raw) : null;
    if (timestamp == null) {
      await _prefs.remove(lastSuccessfulBackupKey);
      _update(clearLastBackupAt: true);
    } else {
      await _prefs.setString(
        lastSuccessfulBackupKey,
        timestamp.toIso8601String(),
      );
      _update(lastBackupAt: timestamp);
    }
  }

  Future<void> dismissFirstLaunchBanner() async {
    final saved = await _prefs.setBool(firstLaunchDismissedKey, true);
    if (saved) _update(firstLaunchDismissed: true);
  }

  Future<void> recordSuccessfulBackupExport({DateTime? at}) async {
    final timestamp = at ?? DateTime.now();
    final current = await _storage.loadState();
    await _storage.saveState(
      current.copyWith(
        settings: {
          ...current.settings,
          'lastBackupExportedAt': timestamp.toIso8601String(),
        },
      ),
    );
    await _prefs.setString(
      lastSuccessfulBackupKey,
      timestamp.toIso8601String(),
    );
    _update(lastBackupAt: timestamp);
  }

  Future<void> snoozeBackupReminder({DateTime? now}) async {
    final snoozedUntil =
        (now ?? DateTime.now()).add(backupReminderSnoozeDuration);
    final saved = await _prefs.setString(
      backupReminderSnoozedUntilKey,
      snoozedUntil.toIso8601String(),
    );
    if (saved) _update(reminderSnoozedUntil: snoozedUntil);
  }
}

final dataProtectionControllerProvider =
    StateNotifierProvider<DataProtectionController, DataProtectionState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final storage = ref.watch(budgetStorageDataSourceProvider);
  return DataProtectionController(prefs, storage);
});