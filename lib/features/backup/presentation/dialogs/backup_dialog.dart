import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/strings/app_strings.dart';

import '../../../../core/errors/failures.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../data_protection/data/storage_persistence_status.dart';
import '../../../data_protection/presentation/providers/data_protection_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../data/services/file_handler.dart';
import '../../domain/entities/backup_data.dart';
import '../providers/backup_providers.dart';

class BackupDialog extends ConsumerStatefulWidget {
  const BackupDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const BackupDialog(),
    );
  }

  @override
  ConsumerState<BackupDialog> createState() => _BackupDialogState();
}

class _BackupDialogState extends ConsumerState<BackupDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _pasteCtrl = TextEditingController();

  BackupData? _previewData;
  String? _errorMessage;
  String? _technicalDetails;
  bool _isProcessing = false;

  String _friendlyError(Object error, {required String fallback}) {
    if (error is ValidationFailure) {
      if (error.message.startsWith('Invalid JSON format:')) {
        return 'This backup file is not valid JSON.';
      }
      return error.message;
    }
    if (error is FormatException &&
        error.message.toString().contains('Backup file is too large')) {
      return 'Backup file is too large. Maximum supported size is 10 MB.';
    }
    if (error is StorageFailure) {
      if (error.message.contains('recovery could not be completed')) {
        return 'Restore and automatic recovery both failed. Your recovery snapshot is still available.';
      }
      if (error.message.contains('restored automatically')) {
        return 'Restore failed. Your previous data was recovered automatically.';
      }
      if (error.message.contains('previous data was restored')) {
        return 'Your previous data was restored, but the recovery snapshot could not be cleared.';
      }
      if (error.message.contains('recovery snapshot')) {
        return 'A recovery snapshot could not be saved. No data was changed.';
      }
    }
    return fallback;
  }

  void _showError(Object error, {required String fallback}) {
    _errorMessage = _friendlyError(error, fallback: fallback);
    _technicalDetails = error.toString();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleExportDownload() async {
    setState(() => _isProcessing = true);
    try {
      await ref.read(backupServiceProvider).downloadBackupFile();
      await ref
          .read(dataProtectionControllerProvider.notifier)
          .recordSuccessfulBackupExport();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Backup file download started'),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _showError(e,
            fallback: 'Could not download your backup. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleExportCopy() async {
    setState(() => _isProcessing = true);
    try {
      final json = await ref.read(backupServiceProvider).exportBackupJson();
      await Clipboard.setData(ClipboardData(text: json));
      await ref
          .read(dataProtectionControllerProvider.notifier)
          .recordSuccessfulBackupExport();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Backup JSON copied to clipboard'),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _showError(e,
            fallback: 'Could not copy your backup. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handlePickFile() async {
    setState(() {
      _errorMessage = null;
      _technicalDetails = null;
      _previewData = null;
      _isProcessing = true;
    });

    try {
      final content = await FileHandler.pickJsonFile();
      if (content == null || content.trim().isEmpty) {
        if (mounted) setState(() => _isProcessing = false);
        return;
      }

      final parsed =
          ref.read(backupServiceProvider).validateBackupString(content);
      setState(() {
        _previewData = parsed;
        _isProcessing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _showError(e,
              fallback: 'Could not read or validate this backup file.');
          _isProcessing = false;
        });
      }
    }
  }

  void _handleValidatePasted() {
    setState(() {
      _errorMessage = null;
      _technicalDetails = null;
      _previewData = null;
    });

    try {
      final parsed =
          ref.read(backupServiceProvider).validateBackupString(_pasteCtrl.text);
      setState(() => _previewData = parsed);
    } catch (e) {
      setState(() => _showError(e,
          fallback:
              'This backup could not be validated. Check the file and try again.'));
    }
  }

  Future<void> _handleConfirmRestore() async {
    if (_previewData == null) return;

    setState(() => _isProcessing = true);
    try {
      final service = ref.read(backupServiceProvider);
      await service.restoreBackup(_previewData!);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup restored successfully: ${_previewData!.categories.length} categories and ${_previewData!.transactions.length} transactions loaded.',
            ),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _showError(e,
              fallback:
                  'Could not restore this backup. Your existing data has been protected where possible.');
        });
      }
    }
  }

  Future<void> _handleUndoRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Undo last restore?'),
        content: const Text(
          'This will replace the current data with the snapshot saved immediately before the last restore.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Undo restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _technicalDetails = null;
    });
    try {
      await ref.read(backupServiceProvider).undoLastRestore();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Previous data restored successfully.'),
          backgroundColor: Theme.of(context).colorScheme.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _showError(
              error,
              fallback:
                  'Could not undo the last restore. The recovery snapshot has been kept.',
            ));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final restoreSnapshot = ref.watch(restoreSnapshotExistsProvider);
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    final transactions =
        ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
    final protection = ref.watch(dataProtectionControllerProvider);
    final persistenceLabel = switch (protection.persistenceStatus) {
      StoragePersistenceStatus.granted =>
        'Enabled — browser storage is protected from automatic eviction',
      StoragePersistenceStatus.denied =>
        'Not granted — browser may automatically clear site data',
      StoragePersistenceStatus.unsupported => 'Not supported by this browser',
      StoragePersistenceStatus.error =>
        'Could not determine browser storage protection',
    };
    final lastBackupLabel = protection.lastBackupAt == null
        ? 'No successful backup export recorded'
        : 'Last backup: ${DateFormat('d MMM yyyy, HH:mm').format(protection.lastBackupAt!)}';

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      title: Row(
        children: [
          Icon(Icons.backup_outlined,
              color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          const Expanded(child: Text('Data Backup & Restore')),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (restoreSnapshot.valueOrNull == true) ...[
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _isProcessing ? null : _handleUndoRestore,
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Undo last restore'),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: .45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outline
                      .withValues(alpha: .15),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        protection.persistenceStatus ==
                                StoragePersistenceStatus.granted
                            ? Icons.shield_outlined
                            : Icons.warning_amber_outlined,
                        color: protection.persistenceStatus ==
                                StoragePersistenceStatus.granted
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.error,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Browser storage protection',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    persistenceLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppStrings.backupStorageExplanation,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lastBackupLabel,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              labelColor: Theme.of(context).colorScheme.primary,
              indicatorColor: Theme.of(context).colorScheme.primary,
              labelPadding: EdgeInsets.symmetric(
                horizontal: textScale >= 1.5 ? 6 : 12,
              ),
              labelStyle: TextStyle(
                fontSize: textScale >= 1.5 ? 10 : 12,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: TextStyle(
                fontSize: textScale >= 1.5 ? 10 : 12,
                fontWeight: FontWeight.w600,
              ),
              tabs: const [
                Tab(text: 'Export Backup'),
                Tab(text: 'Restore Backup'),
              ],
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .errorContainer
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .error
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        color: Theme.of(context).colorScheme.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_technicalDetails != null) ...[
                            const SizedBox(height: 4),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              childrenPadding: const EdgeInsets.only(bottom: 4),
                              dense: true,
                              title: const Text(
                                'Technical details',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: SelectableText(
                                    _technicalDetails!,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(
              height: 280,
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Export Tab
                  SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Export all transactions, categories, and budgets stored on this device into a standardized JSON backup file.',
                          style: TextStyle(
                            fontSize: 13,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? Theme.of(context)
                                        .colorScheme
                                        .onPrimary
                                        .withValues(alpha: 0.05)
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outline
                                  .withValues(alpha: 0.15),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Current Local Data',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text('• Categories: ${categories.length}'),
                              Text('• Transactions: ${transactions.length}'),
                              const Text('• Format: Mizan Backup v2 (JSON)'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              onPressed:
                                  _isProcessing ? null : _handleExportDownload,
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('Download .json file'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                backgroundColor:
                                    Theme.of(context).colorScheme.primary,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Semantics(
                              container: true,
                              explicitChildNodes: true,
                              button: true,
                              label: 'Copy JSON',
                              enabled: !_isProcessing,
                              onTap: _isProcessing ? null : _handleExportCopy,
                              child: ExcludeSemantics(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton.icon(
                                    onPressed: _isProcessing
                                        ? null
                                        : _handleExportCopy,
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Copy JSON'),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Restore Tab
                  SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_previewData == null) ...[
                          Text(
                            'Restore your financial data from a previously exported Mizan JSON backup file.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.tonalIcon(
                            onPressed: _isProcessing ? null : _handlePickFile,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.file_open_outlined),
                            label: const Text('Choose backup file (.json)'),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Or paste backup JSON content directly:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _pasteCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: 'Paste {"version": 2, ...} here',
                              contentPadding: EdgeInsets.all(10),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Semantics(
                              container: true,
                              explicitChildNodes: true,
                              button: true,
                              label: 'Validate & Preview',
                              enabled: !_isProcessing,
                              onTap:
                                  _isProcessing ? null : _handleValidatePasted,
                              child: ExcludeSemantics(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: _isProcessing
                                        ? null
                                        : _handleValidatePasted,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                    ),
                                    child: const Text('Validate & Preview'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.check_circle_outline,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Valid Backup Verified',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '• Exported: ${DateFormat('d MMM yyyy, HH:mm').format(_previewData!.exportedAt)}',
                                ),
                                Text(
                                  '• Categories to restore: ${_previewData!.categories.length}',
                                ),
                                Text(
                                  '• Transactions to restore: ${_previewData!.transactions.length}',
                                ),
                                Text(
                                  '• Backup Format: ${_previewData!.app} v${_previewData!.version}',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    color: Theme.of(context).colorScheme.error,
                                    size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Warning: Restoring will overwrite existing records with this backup.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color:
                                          Theme.of(context).colorScheme.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  setState(() => _previewData = null);
                                },
                                child: const Text('Back'),
                              ),
                              const Spacer(),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(context).colorScheme.error,
                                  foregroundColor:
                                      Theme.of(context).colorScheme.onPrimary,
                                ),
                                onPressed: _isProcessing
                                    ? null
                                    : _handleConfirmRestore,
                                child: _isProcessing
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimary,
                                        ),
                                      )
                                    : const Text('Confirm Restore'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isProcessing ? null : () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
