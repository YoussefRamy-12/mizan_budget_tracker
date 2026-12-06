import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import '../../domain/services/bank_message_parser.dart';
import '../providers/quick_add_providers.dart';
import '../providers/transaction_providers.dart';
import 'add_transaction_dialog.dart';

class PasteMessageDialog extends ConsumerStatefulWidget {
  const PasteMessageDialog({super.key, required this.parentContext});

  final BuildContext parentContext;

  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PasteMessageDialog(parentContext: context),
      );

  @override
  ConsumerState<PasteMessageDialog> createState() => _PasteMessageDialogState();
}

class _PasteMessageDialogState extends ConsumerState<PasteMessageDialog> {
  final _rawController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  ParsedMessage? _parsed;
  TxType? _direction;
  BudgetCategory? _category;
  DateTime _date = DateTime(2026);
  String? _clipboardMessage;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(safeToSpendClockProvider)();
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _rawController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pasteClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      if (data?.text == null || data!.text!.trim().isEmpty) {
        setState(() => _clipboardMessage = AppStrings.pasteClipboardEmpty);
        return;
      }
      setState(() {
        _rawController.text = data.text!;
        _clipboardMessage = null;
      });
    } catch (_) {
      if (mounted) setState(() => _clipboardMessage = AppStrings.pasteClipboardDenied);
    }
  }

  void _parse() {
    final result = BankMessageParser.parse(
      _rawController.text,
      clock: ref.read(safeToSpendClockProvider),
    );
    // Discard the source immediately after parsing. Only safe extracted fields
    // remain in widget state; the source is never sent to storage or logs.
    _rawController.clear();
    final now = ref.read(safeToSpendClockProvider)();
    final categories = ref.read(categoryListNotifierProvider).valueOrNull ?? [];
    final ranked = ref.read(quickAddSuggestedCategoriesProvider).valueOrNull ?? categories;
    setState(() {
      _parsed = result;
      _direction = result.direction == ParsedDirection.expense
          ? TxType.expense
          : result.direction == ParsedDirection.income
              ? TxType.income
              : null;
      _category = ranked.isEmpty ? (categories.isEmpty ? null : categories.first) : ranked.first;
      _date = result.date ?? DateTime(now.year, now.month, now.day);
      _amountController.text = result.amountPiastres == null
          ? ''
          : _formatAmount(result.amountPiastres!);
      _noteController.text = result.merchant ?? '';
    });
  }

  static String _formatAmount(int piastres) =>
      (piastres ~/ 100).toString() +
      '.' +
      (piastres % 100).toString().padLeft(2, '0');

  Future<void> _changeDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() => _date = DateTime(selected.year, selected.month, selected.day));
    }
  }

  void _continueManually() {
    Navigator.of(context).pop();
    Navigator.of(widget.parentContext).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!widget.parentContext.mounted) return;
      AddTransactionDialog.show(widget.parentContext);
    });
  }

  Future<void> _confirm() async {
    final parsedAmount = _amountController.text.trim();
    final amount = _parseAmount(parsedAmount);
    if (amount == null || _direction == null) return;
    if (_direction == TxType.expense && _category == null) return;

    if (_direction == TxType.income) {
      final note = _noteController.text.trim();
      final date = _date;
      Navigator.of(context).pop();
      Navigator.of(widget.parentContext).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!widget.parentContext.mounted) return;
        AddTransactionDialog.show(
          widget.parentContext,
          initialType: TxType.income,
          initialAmountText: parsedAmount,
          initialNote: note,
          initialDate: date,
        );
      });
      return;
    }

    setState(() => _saving = true);
    final category = _category!;
    final note = _noteController.text.trim();
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final notifier = ref.read(transactionListNotifierProvider.notifier);
    try {
      await notifier.addTransaction(
        type: TxType.expense,
        categoryId: category.id,
        amountMinorUnits: amount,
        title: note.isEmpty ? category.name : note,
        note: note,
        date: _date,
        id: id,
      );
      if (!mounted || !widget.parentContext.mounted) return;
      Navigator.of(context).pop();
      Navigator.of(widget.parentContext).pop();
      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
        SnackBar(
          content: Text(AppStrings.quickAddSaved(
            CurrencyFormatters.formatMinorUnits(amount),
            category.name,
          )),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  int? _parseAmount(String value) {
    final digits = StringBuffer();
    for (final rune in value.trim().runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        digits.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        digits.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        digits.writeCharCode(rune);
      }
    }
    final normalized = digits.toString().replaceAll(',', '.');
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(normalized);
    if (match == null) return null;
    try {
      final whole = int.parse(match.group(1)!);
      final fraction = int.parse((match.group(2) ?? '').padRight(2, '0'));
      final total = whole * 100 + fraction;
      return total > 0 && total <= 100000000 ? total : null;
    } catch (_) {
      return null;
    }
  }

  bool get _duplicate {
    final amount = _parseAmount(_amountController.text);
    if (amount == null) return false;
    final note = _noteController.text.trim().toLowerCase();
    final transactions = ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
    return transactions.any((tx) {
      if (tx.type != TxType.expense ||
          tx.amountMinorUnits != amount ||
          tx.date.year != _date.year ||
          tx.date.month != _date.month ||
          tx.date.day != _date.day) return false;
      final existing = (tx.note.isNotEmpty ? tx.note : tx.title).trim().toLowerCase();
      if (note.isEmpty || existing.isEmpty) return note.isEmpty && existing.isEmpty;
      return existing == note ||
          (note.length >= 3 && existing.contains(note)) ||
          (existing.length >= 3 && note.contains(existing));
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final categories = ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    if (_category == null && categories.isNotEmpty) _category = categories.first;
    final amount = _parseAmount(_amountController.text);
    final preview = parsed != null && _direction == TxType.expense && amount != null
        ? ref.watch(quickAddPreviewProvider(amount))
        : null;
    final colors = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(parsed == null ? AppStrings.pasteMessageTitle : AppStrings.pasteReviewTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (parsed == null) ...[
                Text(AppStrings.pasteMessageDescription,
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: AppDesignTokens.space3),
                TextField(
                  key: const ValueKey('paste-message-input'),
                  controller: _rawController,
                  minLines: 5,
                  maxLines: 9,
                  maxLength: BankMessageParser.maximumInputLength,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: AppStrings.pasteMessageField,
                    alignLabelWithHint: true,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey('paste-from-clipboard'),
                    onPressed: _pasteClipboard,
                    icon: const Icon(Icons.content_paste),
                    label: const Text(AppStrings.pasteFromClipboard),
                  ),
                ),
                if (_clipboardMessage != null)
                  _notice(_clipboardMessage!, colors),
                const SizedBox(height: AppDesignTokens.space2),
                FilledButton(
                  onPressed: _rawController.text.trim().isEmpty ? null : _parse,
                  child: const Text(AppStrings.pasteParseAction),
                ),
              ] else if (parsed.direction == ParsedDirection.unknown &&
                  parsed.amountPiastres == null &&
                  parsed.merchant == null) ...[
                _notice(AppStrings.pasteNothingParsed, colors),
                ...parsed.reasons.map((reason) => _reason(reason, colors)),
                const SizedBox(height: AppDesignTokens.space3),
                FilledButton(
                  key: const ValueKey('paste-continue-manually'),
                  onPressed: _continueManually,
                  child: const Text(AppStrings.pasteContinueManually),
                ),
              ] else ...[
                _notice(
                  AppStrings.pasteConfidence(parsed.confidence.name),
                  colors,
                ),
                ...parsed.reasons.map((reason) => _reason(reason, colors)),
                const SizedBox(height: AppDesignTokens.space3),
                TextField(
                  key: const ValueKey('paste-confirm-amount'),
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: AppStrings.quickAddAmountLabel,
                    prefixText: AppStrings.egpPrefix,
                  ),
                ),
                const SizedBox(height: AppDesignTokens.space2),
                TextField(
                  key: const ValueKey('paste-confirm-merchant'),
                  controller: _noteController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: AppStrings.pasteMerchantNote),
                ),
                const SizedBox(height: AppDesignTokens.space3),
                Text(AppStrings.pasteDirection, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppDesignTokens.space1),
                SegmentedButton<TxType>(
                  segments: const [
                    ButtonSegment(value: TxType.expense, label: Text(AppStrings.pasteExpense), icon: Icon(Icons.arrow_downward)),
                    ButtonSegment(value: TxType.income, label: Text(AppStrings.pasteIncome), icon: Icon(Icons.arrow_upward)),
                  ],
                  selected: _direction == null ? <TxType>{} : {_direction!},
                  emptySelectionAllowed: true,
                  onSelectionChanged: (selection) => setState(() => _direction = selection.first),
                ),
                const SizedBox(height: AppDesignTokens.space3),
                if (_direction == TxType.expense) ...[
                  DropdownButtonFormField<BudgetCategory>(
                    key: const ValueKey('paste-confirm-category'),
                    value: _category,
                    decoration: const InputDecoration(labelText: AppStrings.quickAddSuggestedCategories),
                    items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
                    onChanged: (value) => setState(() => _category = value),
                  ),
                  if (preview != null && amount != null) ...[
                    const SizedBox(height: AppDesignTokens.space2),
                    preview.when(
                      data: (value) => value == null
                          ? const SizedBox.shrink()
                          : _notice(
                              value.isOverAllowance
                                  ? AppStrings.quickAddOverAllowance(CurrencyFormatters.formatMinorUnits(value.overByMinorUnits))
                                  : AppStrings.quickAddLeftToday(CurrencyFormatters.formatMinorUnits(value.leftMinorUnits)),
                              colors,
                            ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ],
                ],
                const SizedBox(height: AppDesignTokens.space3),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: AppDesignTokens.iconSmall),
                    const SizedBox(width: AppDesignTokens.space2),
                    Expanded(child: Text(AppStrings.quickAddDateValue(MaterialLocalizations.of(context).formatMediumDate(_date)))),
                    TextButton(onPressed: _changeDate, child: const Text(AppStrings.quickAddChangeDate)),
                  ],
                ),
                if (_duplicate) _notice(AppStrings.pasteDuplicateWarning, colors),
                const SizedBox(height: AppDesignTokens.space2),
                FilledButton(
                  key: const ValueKey('paste-confirm-save'),
                  onPressed: _saving || amount == null || _direction == null ||
                          (_direction == TxType.expense && _category == null)
                      ? null
                      : _confirm,
                  child: Text(_direction == TxType.income ? AppStrings.pasteContinueIncome : AppStrings.pasteConfirmSave),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.csvCancel),
        ),
      ],
    );
  }

  Widget _notice(String message, ColorScheme colors) => Container(
        padding: const EdgeInsets.all(AppDesignTokens.space3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMedium),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: AppDesignTokens.iconSmall, color: colors.onSurfaceVariant),
            const SizedBox(width: AppDesignTokens.space2),
            Expanded(child: Text(message)),
          ],
        ),
      );

  Widget _reason(String message, ColorScheme colors) => Padding(
        padding: const EdgeInsets.only(top: AppDesignTokens.space2),
        child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
      );
}
).firstMatch(normalized);
    if (match == null) return null;
    try {
      final whole = int.parse(match.group(1)!);
      final fraction = int.parse((match.group(2) ?? '').padRight(2, '0'));
      final total = whole * 100 + fraction;
      return total > 0 && total <= 100000000 ? total : null;
    } catch (_) {
      return null;
    }
  }

  bool get _duplicate {
    final amount = _parseAmount(_amountController.text);
    if (amount == null) return false;
    final note = _noteController.text.trim().toLowerCase();
    final transactions = ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
    return transactions.any((tx) {
      if (tx.type != TxType.expense ||
          tx.amountMinorUnits != amount ||
          tx.date.year != _date.year ||
          tx.date.month != _date.month ||
          tx.date.day != _date.day) return false;
      final existing = (tx.note.isNotEmpty ? tx.note : tx.title).trim().toLowerCase();
      if (note.isEmpty || existing.isEmpty) return note.isEmpty && existing.isEmpty;
      return existing == note ||
          (note.length >= 3 && existing.contains(note)) ||
          (existing.length >= 3 && note.contains(existing));
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final categories = ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    if (_category == null && categories.isNotEmpty) _category = categories.first;
    final amount = _parseAmount(_amountController.text);
    final preview = parsed != null && _direction == TxType.expense && amount != null
        ? ref.watch(quickAddPreviewProvider(amount))
        : null;
    final colors = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(parsed == null ? AppStrings.pasteMessageTitle : AppStrings.pasteReviewTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (parsed == null) ...[
                Text(AppStrings.pasteMessageDescription,
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: AppDesignTokens.space3),
                TextField(
                  key: const ValueKey('paste-message-input'),
                  controller: _rawController,
                  minLines: 5,
                  maxLines: 9,
                  maxLength: BankMessageParser.maximumInputLength,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: AppStrings.pasteMessageField,
                    alignLabelWithHint: true,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey('paste-from-clipboard'),
                    onPressed: _pasteClipboard,
                    icon: const Icon(Icons.content_paste),
                    label: const Text(AppStrings.pasteFromClipboard),
                  ),
                ),
                if (_clipboardMessage != null)
                  _notice(_clipboardMessage!, colors),
                const SizedBox(height: AppDesignTokens.space2),
                FilledButton(
                  onPressed: _rawController.text.trim().isEmpty ? null : _parse,
                  child: const Text(AppStrings.pasteParseAction),
                ),
              ] else if (parsed.direction == ParsedDirection.unknown &&
                  parsed.amountPiastres == null &&
                  parsed.merchant == null) ...[
                _notice(AppStrings.pasteNothingParsed, colors),
                ...parsed.reasons.map((reason) => _reason(reason, colors)),
                const SizedBox(height: AppDesignTokens.space3),
                FilledButton(
                  key: const ValueKey('paste-continue-manually'),
                  onPressed: _continueManually,
                  child: const Text(AppStrings.pasteContinueManually),
                ),
              ] else ...[
                _notice(
                  AppStrings.pasteConfidence(parsed.confidence.name),
                  colors,
                ),
                ...parsed.reasons.map((reason) => _reason(reason, colors)),
                const SizedBox(height: AppDesignTokens.space3),
                TextField(
                  key: const ValueKey('paste-confirm-amount'),
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: AppStrings.quickAddAmountLabel,
                    prefixText: AppStrings.egpPrefix,
                  ),
                ),
                const SizedBox(height: AppDesignTokens.space2),
                TextField(
                  key: const ValueKey('paste-confirm-merchant'),
                  controller: _noteController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: AppStrings.pasteMerchantNote),
                ),
                const SizedBox(height: AppDesignTokens.space3),
                Text(AppStrings.pasteDirection, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppDesignTokens.space1),
                SegmentedButton<TxType>(
                  segments: const [
                    ButtonSegment(value: TxType.expense, label: Text(AppStrings.pasteExpense), icon: Icon(Icons.arrow_downward)),
                    ButtonSegment(value: TxType.income, label: Text(AppStrings.pasteIncome), icon: Icon(Icons.arrow_upward)),
                  ],
                  selected: _direction == null ? <TxType>{} : {_direction!},
                  emptySelectionAllowed: true,
                  onSelectionChanged: (selection) => setState(() => _direction = selection.first),
                ),
                const SizedBox(height: AppDesignTokens.space3),
                if (_direction == TxType.expense) ...[
                  DropdownButtonFormField<BudgetCategory>(
                    key: const ValueKey('paste-confirm-category'),
                    value: _category,
                    decoration: const InputDecoration(labelText: AppStrings.quickAddSuggestedCategories),
                    items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
                    onChanged: (value) => setState(() => _category = value),
                  ),
                  if (preview != null && amount != null) ...[
                    const SizedBox(height: AppDesignTokens.space2),
                    preview.when(
                      data: (value) => value == null
                          ? const SizedBox.shrink()
                          : _notice(
                              value.isOverAllowance
                                  ? AppStrings.quickAddOverAllowance(CurrencyFormatters.formatMinorUnits(value.overByMinorUnits))
                                  : AppStrings.quickAddLeftToday(CurrencyFormatters.formatMinorUnits(value.leftMinorUnits)),
                              colors,
                            ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ],
                ],
                const SizedBox(height: AppDesignTokens.space3),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: AppDesignTokens.iconSmall),
                    const SizedBox(width: AppDesignTokens.space2),
                    Expanded(child: Text(AppStrings.quickAddDateValue(MaterialLocalizations.of(context).formatMediumDate(_date)))),
                    TextButton(onPressed: _changeDate, child: const Text(AppStrings.quickAddChangeDate)),
                  ],
                ),
                if (_duplicate) _notice(AppStrings.pasteDuplicateWarning, colors),
                const SizedBox(height: AppDesignTokens.space2),
                FilledButton(
                  key: const ValueKey('paste-confirm-save'),
                  onPressed: _saving || amount == null || _direction == null ||
                          (_direction == TxType.expense && _category == null)
                      ? null
                      : _confirm,
                  child: Text(_direction == TxType.income ? AppStrings.pasteContinueIncome : AppStrings.pasteConfirmSave),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.csvCancel),
        ),
      ],
    );
  }

  Widget _notice(String message, ColorScheme colors) => Container(
        padding: const EdgeInsets.all(AppDesignTokens.space3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMedium),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: AppDesignTokens.iconSmall, color: colors.onSurfaceVariant),
            const SizedBox(width: AppDesignTokens.space2),
            Expanded(child: Text(message)),
          ],
        ),
      );

  Widget _reason(String message, ColorScheme colors) => Padding(
        padding: const EdgeInsets.only(top: AppDesignTokens.space2),
        child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
      );
}
