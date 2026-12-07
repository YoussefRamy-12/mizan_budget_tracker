import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/undo_snack_bar.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
import '../../domain/entities/tx_type.dart';
import '../../domain/services/quick_add_amount_parser.dart';
import 'add_transaction_dialog.dart';
import 'paste_message_dialog.dart';
import '../providers/quick_add_providers.dart';
import '../providers/transaction_providers.dart';

class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet(
      {super.key, required this.parentContext, this.preferredCategoryId});

  final BuildContext parentContext;
  final String? preferredCategoryId;

  static Future<void> show(BuildContext context,
      {String? preferredCategoryId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickAddSheet(
        parentContext: context,
        preferredCategoryId: preferredCategoryId,
      ),
    );
  }

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _amountFocusNode = FocusNode();
  late DateTime _date;
  String? _amountError;
  String? _saveError;
  bool _showMore = false;
  bool _showAllCategories = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(safeToSpendClockProvider)();
    _date = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amountFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _amountFocusNode.dispose();
    super.dispose();
  }

  int? get _amountMinorUnits =>
      QuickAddAmountParser.tryParse(_amountController.text);

  String? _validateAmount() {
    final input = _amountController.text.trim();
    if (input.isEmpty) return AppStrings.quickAddAmountRequired;
    try {
      QuickAddAmountParser.parse(input);
      return null;
    } on FormatException catch (error) {
      if (error.message.contains('EGP 1,000,000')) {
        return AppStrings.quickAddAmountTooLarge;
      }
      return AppStrings.quickAddInvalidAmount;
    }
  }

  Future<void> _save(BudgetCategory category) async {
    // Guard synchronously as well as disabling the rebuilt controls: a stale
    // chip callback can still be invoked before Flutter completes the frame.
    if (_isSaving) return;

    final amountError = _validateAmount();
    if (amountError != null) {
      setState(() {
        _amountError = amountError;
        _saveError = null;
      });
      _amountFocusNode.requestFocus();
      return;
    }

    final amount = _amountMinorUnits!;
    final transactionId = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _isSaving = true;
      _amountError = null;
      _saveError = null;
    });

    final notifier = ref.read(transactionListNotifierProvider.notifier);
    try {
      final note = _noteController.text.trim();
      final saved = await notifier.addTransaction(
        type: TxType.expense,
        categoryId: category.id,
        amountMinorUnits: amount,
        title: note.isEmpty ? category.name : note,
        note: note,
        date: _date,
        id: transactionId,
      );
      if (!saved) throw StateError('Quick Add transaction was not saved');
      if (!mounted || !widget.parentContext.mounted) return;
      final parentContext = widget.parentContext;
      final sheetRoute = ModalRoute.of(context);
      Navigator.of(context).pop();
      // Wait until the modal route is fully removed. ScaffoldMessenger only
      // starts a SnackBar's timeout while its owning route is current.
      await sheetRoute?.completed;
      if (!parentContext.mounted) return;
      showUndoSnackBar(
        parentContext,
        content: Text(
          AppStrings.quickAddSaved(
            CurrencyFormatters.formatMinorUnits(amount),
            category.name,
          ),
        ),
        undoLabel: AppStrings.quickAddUndo,
        onUndo: () async {
          try {
            await notifier.deleteTransaction(transactionId);
          } catch (_) {
            if (parentContext.mounted) {
              ScaffoldMessenger.of(parentContext).showSnackBar(
                const SnackBar(
                  content: Text(AppStrings.quickAddUndoFailed),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        },
        duration: const Duration(seconds: 5),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError = AppStrings.quickAddSaveFailed;
        });
      }
    }
  }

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

  void _openFullForm() {
    final amount = _amountController.text;
    final note = _noteController.text;
    final date = _date;
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!widget.parentContext.mounted) return;
      AddTransactionDialog.show(
        widget.parentContext,
        initialType: TxType.expense,
        initialAmountText: amount,
        initialNote: note,
        initialDate: date,
      );
    });
  }

  List<BudgetCategory> _prioritizeCategory(
    List<BudgetCategory> categories,
    String? preferredId,
  ) {
    if (preferredId == null) return categories;
    final index =
        categories.indexWhere((category) => category.id == preferredId);
    if (index <= 0) return categories;
    return [categories[index], ...categories.where((c) => c.id != preferredId)];
  }

  @override
  Widget build(BuildContext context) {
    final allCategories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    final suggestionsAsync = ref.watch(quickAddSuggestedCategoriesProvider);
    final suggestions = suggestionsAsync.valueOrNull ?? [];
    final visibleCategories = _showAllCategories
        ? allCategories
        : _prioritizeCategory(suggestions, widget.preferredCategoryId);
    final amount = _amountMinorUnits;
    final previewAsync =
        amount == null ? null : ref.watch(quickAddPreviewProvider(amount));
    final colors = Theme.of(context).colorScheme;

    return AnimatedPadding(
      duration: AppDesignTokens.durationFast,
      curve: AppDesignTokens.curveStandard,
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height *
                  AppDesignTokens.sheetMaxHeightFactor,
            ),
            child: Material(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppDesignTokens.radiusHero),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDesignTokens.space5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: AppDesignTokens.space8,
                        height: AppDesignTokens.space1,
                        decoration: BoxDecoration(
                          color: colors.onSurfaceVariant.withValues(alpha: .35),
                          borderRadius:
                              BorderRadius.circular(AppDesignTokens.radiusPill),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDesignTokens.space4),
                    Text(
                      AppStrings.quickAddTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppDesignTokens.space3),
                    TextField(
                      key: const ValueKey('quick-add-amount'),
                      controller: _amountController,
                      focusNode: _amountFocusNode,
                      autofocus: true,
                      enabled: !_isSaving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: false,
                      ),
                      textInputAction: TextInputAction.done,
                      onChanged: (_) {
                        setState(() {
                          _amountError = null;
                          _saveError = null;
                        });
                      },
                      decoration: InputDecoration(
                        labelText: AppStrings.quickAddAmountLabel,
                        hintText: AppStrings.quickAddAmountHint,
                        prefixText: AppStrings.egpPrefix,
                        errorText: _amountError,
                      ),
                    ),
                    const SizedBox(height: AppDesignTokens.space2),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('quick-add-paste-message'),
                        onPressed: _isSaving
                            ? null
                            : () =>
                                PasteMessageDialog.show(widget.parentContext),
                        icon: const Icon(Icons.content_paste),
                        label: const Text(AppStrings.pasteMessageAction),
                      ),
                    ),
                    if (previewAsync != null) ...[
                      const SizedBox(height: AppDesignTokens.space2),
                      previewAsync.when(
                        data: (preview) {
                          if (preview == null) return const SizedBox.shrink();
                          final message = preview.isOverAllowance
                              ? AppStrings.quickAddOverAllowance(
                                  CurrencyFormatters.formatMinorUnits(
                                      preview.overByMinorUnits),
                                )
                              : AppStrings.quickAddLeftToday(
                                  CurrencyFormatters.formatMinorUnits(
                                      preview.leftMinorUnits),
                                );
                          return Semantics(
                            liveRegion: true,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  preview.isOverAllowance
                                      ? Icons.info_outline
                                      : Icons.account_balance_wallet_outlined,
                                  size: AppDesignTokens.iconSmall,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(width: AppDesignTokens.space2),
                                Expanded(
                                  child: Text(
                                    message,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                      ),
                    ],
                    const SizedBox(height: AppDesignTokens.space4),
                    Text(
                      AppStrings.quickAddSuggestedCategories,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppDesignTokens.space2),
                    if (suggestionsAsync.isLoading && allCategories.isEmpty)
                      const Center(child: CircularProgressIndicator())
                    else if (allCategories.isEmpty)
                      Text(
                        AppStrings.quickAddNoCategories,
                        style: Theme.of(context).textTheme.bodyMedium,
                      )
                    else
                      Wrap(
                        spacing: AppDesignTokens.space2,
                        runSpacing: AppDesignTokens.space2,
                        children: [
                          ...visibleCategories.map(
                            (category) => ActionChip(
                              key:
                                  ValueKey('quick-add-category-${category.id}'),
                              avatar:
                                  Icon(category.icon, color: category.color),
                              label: Text(category.name),
                              onPressed:
                                  _isSaving ? null : () => _save(category),
                            ),
                          ),
                          ActionChip(
                            key: const ValueKey('quick-add-all-categories'),
                            label: Text(
                              _showAllCategories
                                  ? AppStrings.quickAddShowSuggested
                                  : AppStrings.quickAddAllCategories,
                            ),
                            onPressed: _isSaving
                                ? null
                                : () => setState(() {
                                      _showAllCategories = !_showAllCategories;
                                    }),
                          ),
                        ],
                      ),
                    if (_saveError != null) ...[
                      const SizedBox(height: AppDesignTokens.space2),
                      Text(
                        _saveError!,
                        style: TextStyle(color: colors.error),
                      ),
                    ],
                    const SizedBox(height: AppDesignTokens.space3),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => setState(() => _showMore = !_showMore),
                        icon: Icon(
                            _showMore ? Icons.expand_less : Icons.expand_more),
                        label: Text(
                          _showMore
                              ? AppStrings.quickAddLess
                              : AppStrings.quickAddMore,
                        ),
                      ),
                    ),
                    if (_showMore) ...[
                      TextField(
                        key: const ValueKey('quick-add-note'),
                        controller: _noteController,
                        enabled: !_isSaving,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: AppStrings.quickAddNote,
                        ),
                      ),
                      const SizedBox(height: AppDesignTokens.space2),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: AppDesignTokens.iconSmall),
                          const SizedBox(width: AppDesignTokens.space2),
                          Expanded(
                            child: Text(
                              AppStrings.quickAddDateValue(
                                  DateFormat.yMMMd().format(_date)),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: _isSaving ? null : _changeDate,
                            child: const Text(AppStrings.quickAddChangeDate),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _isSaving ? null : _openFullForm,
                          icon: const Icon(Icons.open_in_new),
                          label: const Text(AppStrings.quickAddOpenFullForm),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppDesignTokens.space2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
