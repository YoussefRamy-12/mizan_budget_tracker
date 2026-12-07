import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../backup/data/services/file_handler.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../goals/presentation/providers/goal_providers.dart';
import '../../domain/services/csv_exporter.dart';
import '../providers/transaction_providers.dart';

typedef CsvDownloadCallback = Future<void> Function({
  required String fileName,
  required String content,
});

final csvDownloadCallbackProvider = Provider<CsvDownloadCallback>(
  (ref) => FileHandler.downloadCsv,
);

class CsvExportDialog extends ConsumerStatefulWidget {
  const CsvExportDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (_) => const CsvExportDialog(),
      );

  @override
  ConsumerState<CsvExportDialog> createState() => _CsvExportDialogState();
}

class _CsvExportDialogState extends ConsumerState<CsvExportDialog> {
  CsvDateFilterPreset _preset = CsvDateFilterPreset.allTime;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isExporting = false;
  String? _error;

  Future<void> _pickStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate ?? _endDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: _endDate ?? DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() {
        _startDate = DateTime(selected.year, selected.month, selected.day);
        _error = null;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate ?? DateTime.now(),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() {
        _endDate = DateTime(selected.year, selected.month, selected.day);
        _error = null;
      });
    }
  }

  Future<void> _export() async {
    final transactions =
        ref.read(transactionListNotifierProvider).valueOrNull ?? [];
    final categories = ref.read(categoryListNotifierProvider).valueOrNull ?? [];

    if (_preset == CsvDateFilterPreset.custom &&
        (_startDate == null || _endDate == null)) {
      setState(() => _error = AppStrings.csvInvalidRange);
      return;
    }

    setState(() {
      _error = null;
      _isExporting = true;
    });

    try {
      final goals = await ref.read(goalRepositoryProvider).getGoals();
      final result = CsvExporter.exportTransactions(
        transactions: transactions,
        categories: categories,
        goals: goals,
        filter: CsvExportFilter(
          preset: _preset,
          startDate: _startDate,
          endDate: _endDate,
        ),
      );
      if (result.rowCount == 0 || result.content == null) {
        setState(() {
          _error = AppStrings.csvNoTransactions;
          _isExporting = false;
        });
        return;
      }

      final timestamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
      await ref.read(csvDownloadCallbackProvider)(
        fileName: 'mizan_transactions_$timestamp.csv',
        content: result.content!,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.csvExportStarted)),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is ArgumentError
              ? AppStrings.csvInvalidRange
              : AppStrings.csvExportFailed;
          _isExporting = false;
        });
      }
    }
  }

  String _dateLabel(DateTime? date, String fallback) =>
      date == null ? fallback : DateFormat('d MMM yyyy').format(date);

  @override
  Widget build(BuildContext context) {
    final transactionsState = ref.watch(transactionListNotifierProvider);
    final categoriesState = ref.watch(categoryListNotifierProvider);
    final isDataLoading =
        transactionsState.isLoading || categoriesState.isLoading;
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text(AppStrings.csvExportTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.csvDateRange,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppDesignTokens.space2),
          DropdownButtonFormField<CsvDateFilterPreset>(
            value: _preset,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppDesignTokens.space3,
                vertical: AppDesignTokens.space2,
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: CsvDateFilterPreset.allTime,
                child: Text(AppStrings.csvAllTime),
              ),
              DropdownMenuItem(
                value: CsvDateFilterPreset.thisMonth,
                child: Text(AppStrings.csvThisMonth),
              ),
              DropdownMenuItem(
                value: CsvDateFilterPreset.lastThreeMonths,
                child: Text(AppStrings.csvLastThreeMonths),
              ),
              DropdownMenuItem(
                value: CsvDateFilterPreset.custom,
                child: Text(AppStrings.csvCustomRange),
              ),
            ],
            onChanged: _isExporting
                ? null
                : (value) => setState(() {
                      _preset = value ?? CsvDateFilterPreset.allTime;
                      _error = null;
                    }),
          ),
          if (_preset == CsvDateFilterPreset.custom) ...[
            const SizedBox(height: AppDesignTokens.space3),
            OutlinedButton.icon(
              onPressed: _isExporting ? null : _pickStartDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                _dateLabel(_startDate, AppStrings.csvChooseStartDate),
              ),
            ),
            const SizedBox(height: AppDesignTokens.space2),
            OutlinedButton.icon(
              onPressed: _isExporting ? null : _pickEndDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _dateLabel(_endDate, AppStrings.csvChooseEndDate),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppDesignTokens.space3),
            Text(_error!, style: TextStyle(color: colors.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.csvCancel),
        ),
        FilledButton.icon(
          onPressed: _isExporting || isDataLoading ? null : _export,
          icon: _isExporting || isDataLoading
              ? const SizedBox.square(
                  dimension: AppDesignTokens.space4,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_outlined),
          label: const Text(AppStrings.csvDownload),
        ),
      ],
    );
  }
}
