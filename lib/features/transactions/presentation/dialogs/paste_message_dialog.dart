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
import '../../domain/services/merchant_category_memory.dart';
import '../../domain/services/quick_add_amount_parser.dart';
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
  final List<ParsedMessage> _parsedMessages = [];
  final Set<String> _savedPasteTransactionIds = {};
  int _currentIndex = 0;
  bool _allowPop = false;

  ParsedMessage? get _parsed =>
      _parsedMessages.isEmpty ? null : _parsedMessages[_currentIndex];
  TxType? _direction;
  BudgetCategory? _category;
  late DateTime _date;
  String? _clipboardMessage;
  bool _saving = false;
  bool _parsing = false;
  bool _categoryManuallySelected = false;
  MerchantCategorySuggestion? _merchantSuggestion;
  List<BudgetCategory> _rankedCategories = const [];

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
      if (mounted) {
        setState(() => _clipboardMessage = AppStrings.pasteClipboardDenied);
      }
    }
  }

  Future<void> _parse() async {
    if (_parsing) return;
    final results = BankMessageParser.parseMessages(
      _rawController.text,
      clock: ref.read(safeToSpendClockProvider),
    );
    // Discard the source immediately after parsing. Only safe extracted fields
    // remain in widget state; the source is never sent to storage or logs.
    _rawController.clear();
    if (results.isEmpty) return;

    setState(() {
      _parsing = true;
      _clipboardMessage = null;
    });
    final now = ref.read(safeToSpendClockProvider)();
    try {
      final memory = await ref.read(merchantCategoryMemoryIndexProvider.future);
      if (!mounted) return;
      final categories =
          ref.read(categoryListNotifierProvider).valueOrNull ?? [];
      final ranked =
          ref.read(quickAddSuggestedCategoriesProvider).valueOrNull ??
              categories;
      setState(() {
        _parsedMessages
          ..clear()
          ..addAll(results);
        _currentIndex = 0;
        _parsing = false;
        _loadParsedResult(results.first, now, ranked, categories, memory);
      });
    } catch (_) {
      if (mounted) setState(() => _parsing = false);
    }
  }

  void _loadParsedResult(
    ParsedMessage result,
    DateTime now,
    List<BudgetCategory> ranked,
    List<BudgetCategory> categories,
    MerchantCategoryMemoryIndex memory,
  ) {
    _direction = result.direction == ParsedDirection.expense
        ? TxType.expense
        : result.direction == ParsedDirection.income
            ? TxType.income
            : null;
    _rankedCategories = ranked.isEmpty ? categories : ranked;
    _noteController.text = result.merchant ?? '';
    _merchantSuggestion = _direction == TxType.expense
        ? memory.suggest(_noteController.text)
        : null;
    _categoryManuallySelected = false;
    _category =
        _defaultCategoryForSuggestion(_merchantSuggestion, _rankedCategories);
    _date = result.date ?? DateTime(now.year, now.month, now.day);
    _amountController.text = result.amountPiastres == null
        ? ''
        : _formatAmount(result.amountPiastres!);
  }

  BudgetCategory? _defaultCategoryForSuggestion(
    MerchantCategorySuggestion? suggestion,
    List<BudgetCategory> ranked,
  ) {
    if (suggestion?.confidence == MerchantCategoryConfidence.confident) {
      return suggestion!.category;
    }
    if (suggestion?.confidence == MerchantCategoryConfidence.tentative) {
      final tentativeId = suggestion!.category?.id;
      for (final category in ranked) {
        if (category.id != tentativeId) return category;
      }
      return null;
    }
    return ranked.isEmpty ? null : ranked.first;
  }

  void _onMerchantChanged(String value) {
    final memory = ref.read(merchantCategoryMemoryIndexProvider).valueOrNull;
    setState(() {
      _merchantSuggestion =
          _direction == TxType.expense ? memory?.suggest(value) : null;
      if (!_categoryManuallySelected) {
        _category = _defaultCategoryForSuggestion(
            _merchantSuggestion, _rankedCategories);
      }
    });
  }

  List<BudgetCategory> _visibleCategoryChoices(
    List<BudgetCategory> categories,
  ) {
    final ranked = _rankedCategories.isEmpty ? categories : _rankedCategories;
    final ordered = [
      ...ranked,
      ...categories.where(
        (category) => !ranked.any((item) => item.id == category.id),
      ),
    ];
    final suggested = _merchantSuggestion?.category;
    if (suggested == null) return ordered;
    return [
      suggested,
      ...ordered.where((category) => category.id != suggested.id),
    ];
  }

  static String _formatAmount(int piastres) => [
        (piastres ~/ 100).toString(),
        (piastres % 100).toString().padLeft(2, '0'),
      ].join('.');

  Future<void> _changeDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(
          () => _date = DateTime(selected.year, selected.month, selected.day));
    }
  }

  void _continueManually() {
    _allowPop = true;
    Navigator.of(context).pop();
    Navigator.of(widget.parentContext).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!widget.parentContext.mounted) return;
      AddTransactionDialog.show(widget.parentContext);
    });
  }

  Future<void> _requestClose() async {
    if (_saving) return;
    final remaining = _parsedMessages.length - _currentIndex;
    if (_parsedMessages.length <= 1 || remaining <= 0) {
      _allowPop = true;
      Navigator.of(context).pop();
      return;
    }

    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.pasteDiscardTitle),
        content: Text(AppStrings.pasteDiscardWarning(remaining)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStrings.pasteKeepReviewing),
          ),
          FilledButton(
            key: const ValueKey('paste-discard-remaining'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStrings.pasteDiscard),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      _allowPop = true;
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirm() async {
    final parsedAmount = _amountController.text.trim();
    final amount = _parseAmount(parsedAmount);
    if (amount == null || _direction == null) return;
    if (_direction == TxType.expense && _category == null) return;

    // Preserve the existing single-income handoff to the full transaction
    // form. In a multi-message flow every item is explicitly saved here so
    // advancing cannot silently discard the rest of the parsed list.
    if (_direction == TxType.income && _parsedMessages.length == 1) {
      final note = _noteController.text.trim();
      final date = _date;
      _allowPop = true;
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
    final type = _direction!;
    final category = _category;
    final note = _noteController.text.trim();
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final notifier = ref.read(transactionListNotifierProvider.notifier);
    try {
      final saved = await notifier.addTransaction(
        type: type,
        categoryId: type == TxType.expense ? category!.id : null,
        amountMinorUnits: amount,
        title: note.isEmpty ? (category?.name ?? 'Income') : note,
        note: note,
        date: _date,
        id: id,
      );
      if (!saved || !mounted || !widget.parentContext.mounted) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      _savedPasteTransactionIds.add(id);

      if (_currentIndex + 1 < _parsedMessages.length) {
        final now = ref.read(safeToSpendClockProvider)();
        final memory =
            await ref.read(merchantCategoryMemoryIndexProvider.future);
        if (!mounted) return;
        final categories =
            ref.read(categoryListNotifierProvider).valueOrNull ?? [];
        final ranked =
            ref.read(quickAddSuggestedCategoriesProvider).valueOrNull ??
                categories;
        setState(() {
          _currentIndex++;
          _saving = false;
          _loadParsedResult(
              _parsedMessages[_currentIndex], now, ranked, categories, memory);
        });
        return;
      }

      _allowPop = true;
      Navigator.of(context).pop();
      Navigator.of(widget.parentContext).pop();
      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
        SnackBar(
          content: Text(AppStrings.pasteBatchSaved(_parsedMessages.length)),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  int? _parseAmount(String value) => QuickAddAmountParser.tryParse(value);

  bool get _duplicate {
    final amount = _parseAmount(_amountController.text);
    if (amount == null) return false;
    final note = _noteController.text.trim().toLowerCase();
    final transactions =
        ref.watch(transactionListNotifierProvider).valueOrNull ?? [];
    return transactions.any((tx) {
      if (tx.type != TxType.expense ||
          tx.amountMinorUnits != amount ||
          tx.date.year != _date.year ||
          tx.date.month != _date.month ||
          tx.date.day != _date.day) {
        return false;
      }
      // Earlier items saved from this same paste are duplicates by amount and
      // date, even when their extracted merchant notes differ.
      if (_savedPasteTransactionIds.contains(tx.id)) return true;
      final existing =
          (tx.note.isNotEmpty ? tx.note : tx.title).trim().toLowerCase();
      if (note.isEmpty || existing.isEmpty) {
        return note.isEmpty && existing.isEmpty;
      }
      return existing == note ||
          (note.length >= 3 && existing.contains(note)) ||
          (existing.length >= 3 && note.contains(existing));
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    if (_category == null && categories.isNotEmpty) {
      _category = categories.first;
    }
    final amount = _parseAmount(_amountController.text);
    final preview =
        parsed != null && _direction == TxType.expense && amount != null
            ? ref.watch(quickAddPreviewProvider(amount))
            : null;
    final colors = Theme.of(context).colorScheme;

    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _requestClose();
      },
      child: AlertDialog(
        title: Text(parsed == null
            ? AppStrings.pasteMessageTitle
            : AppStrings.pasteReviewTitle),
        content: SizedBox(
          width: double.maxFinite,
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
                    onPressed: _parsing || _rawController.text.trim().isEmpty
                        ? null
                        : _parse,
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
                  if (_parsedMessages.length > 1) ...[
                    _notice(
                      AppStrings.pasteReviewProgress(
                        _parsedMessages.length,
                        _currentIndex + 1,
                      ),
                      colors,
                    ),
                    const SizedBox(height: AppDesignTokens.space2),
                  ],
                  _notice(
                    AppStrings.pasteConfidence(parsed.confidence.name),
                    colors,
                  ),
                  ...parsed.reasons.map((reason) => _reason(reason, colors)),
                  const SizedBox(height: AppDesignTokens.space3),
                  TextField(
                    key: const ValueKey('paste-confirm-amount'),
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: AppStrings.quickAddAmountLabel,
                      prefixText: AppStrings.egpPrefix,
                    ),
                  ),
                  const SizedBox(height: AppDesignTokens.space2),
                  TextField(
                    key: const ValueKey('paste-confirm-merchant'),
                    controller: _noteController,
                    onChanged: _onMerchantChanged,
                    decoration: const InputDecoration(
                        labelText: AppStrings.pasteMerchantNote),
                  ),
                  const SizedBox(height: AppDesignTokens.space3),
                  Text(AppStrings.pasteDirection,
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: AppDesignTokens.space1),
                  SegmentedButton<TxType>(
                    segments: const [
                      ButtonSegment(
                          value: TxType.expense,
                          label: Text(AppStrings.pasteExpense),
                          icon: Icon(Icons.arrow_downward)),
                      ButtonSegment(
                          value: TxType.income,
                          label: Text(AppStrings.pasteIncome),
                          icon: Icon(Icons.arrow_upward)),
                    ],
                    selected: _direction == null ? <TxType>{} : {_direction!},
                    emptySelectionAllowed: true,
                    onSelectionChanged: (selection) =>
                        setState(() => _direction = selection.first),
                  ),
                  const SizedBox(height: AppDesignTokens.space3),
                  if (_direction == TxType.expense) ...[
                    Text(
                      AppStrings.quickAddSuggestedCategories,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    if (_merchantSuggestion?.confidence ==
                            MerchantCategoryConfidence.confident &&
                        _merchantSuggestion?.category != null) ...[
                      const SizedBox(height: AppDesignTokens.space1),
                      Text(
                        AppStrings.merchantMemoryConfidentReason(
                          _merchantSuggestion!.category!.name,
                          _merchantSuggestion!.matchCount,
                        ),
                        key: const ValueKey('merchant-memory-reason'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ] else if (_merchantSuggestion?.confidence ==
                            MerchantCategoryConfidence.tentative &&
                        _merchantSuggestion?.category != null) ...[
                      const SizedBox(height: AppDesignTokens.space1),
                      Text(
                        AppStrings.merchantMemoryTentativeReason(
                          _merchantSuggestion!.category!.name,
                        ),
                        key: const ValueKey('merchant-memory-reason'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppDesignTokens.space2),
                    Wrap(
                      spacing: AppDesignTokens.space2,
                      runSpacing: AppDesignTokens.space1,
                      children: _visibleCategoryChoices(categories).map((c) {
                        return ChoiceChip(
                          key: ValueKey('paste-category-chip-${c.id}'),
                          label: Text(c.name),
                          selected: _category?.id == c.id,
                          onSelected: (selected) {
                            if (!selected) return;
                            setState(() {
                              _category = c;
                              _categoryManuallySelected = true;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    if (preview != null && amount != null) ...[
                      const SizedBox(height: AppDesignTokens.space2),
                      preview.when(
                        data: (value) => value == null
                            ? const SizedBox.shrink()
                            : _notice(
                                value.isOverAllowance
                                    ? AppStrings.quickAddOverAllowance(
                                        CurrencyFormatters.formatMinorUnits(
                                            value.overByMinorUnits))
                                    : AppStrings.quickAddLeftToday(
                                        CurrencyFormatters.formatMinorUnits(
                                            value.leftMinorUnits)),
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
                      const Icon(Icons.calendar_today_outlined,
                          size: AppDesignTokens.iconSmall),
                      const SizedBox(width: AppDesignTokens.space2),
                      Expanded(
                          child: Text(AppStrings.quickAddDateValue(
                              MaterialLocalizations.of(context)
                                  .formatMediumDate(_date)))),
                      TextButton(
                          onPressed: _changeDate,
                          child: const Text(AppStrings.quickAddChangeDate)),
                    ],
                  ),
                  if (_duplicate)
                    _notice(AppStrings.pasteDuplicateWarning, colors),
                  const SizedBox(height: AppDesignTokens.space2),
                  FilledButton(
                    key: const ValueKey('paste-confirm-save'),
                    onPressed: _saving ||
                            amount == null ||
                            _direction == null ||
                            (_direction == TxType.expense && _category == null)
                        ? null
                        : _confirm,
                    child: Text(_parsedMessages.length > 1
                        ? _currentIndex + 1 < _parsedMessages.length
                            ? AppStrings.pasteSaveAndContinue
                            : AppStrings.pasteConfirmSaveTransaction
                        : _direction == TxType.income
                            ? AppStrings.pasteContinueIncome
                            : AppStrings.pasteConfirmSave),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _requestClose,
            child: const Text(AppStrings.csvCancel),
          ),
        ],
      ),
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
            Icon(Icons.info_outline,
                size: AppDesignTokens.iconSmall,
                color: colors.onSurfaceVariant),
            const SizedBox(width: AppDesignTokens.space2),
            Expanded(child: Text(message)),
          ],
        ),
      );

  Widget _reason(String message, ColorScheme colors) => Padding(
        padding: const EdgeInsets.only(top: AppDesignTokens.space2),
        child: Text(message,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.onSurfaceVariant)),
      );
}
