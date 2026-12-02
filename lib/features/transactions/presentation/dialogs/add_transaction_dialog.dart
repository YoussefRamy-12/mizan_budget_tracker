import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/widgets/amount_keypad.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/entities/tx_type.dart';
import '../../domain/validation/transaction_validator.dart';
import '../providers/transaction_providers.dart';

class AddTransactionDialog extends ConsumerStatefulWidget {
  const AddTransactionDialog({
    super.key,
    this.initialType = TxType.expense,
    this.transactionToEdit,
  });

  final TxType initialType;
  final MoneyTransaction? transactionToEdit;

  static Future<void> show(
    BuildContext context, {
    TxType initialType = TxType.expense,
    MoneyTransaction? transactionToEdit,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      useSafeArea: true,
      backgroundColor: AppDesignTokens.transparent,
      builder: (ctx) => AddTransactionDialog(
        initialType: initialType,
        transactionToEdit: transactionToEdit,
      ),
    );
  }

  @override
  ConsumerState<AddTransactionDialog> createState() =>
      _AddTransactionDialogState();
}

class _AddTransactionDialogState extends ConsumerState<AddTransactionDialog> {
  late TxType _type;
  BudgetCategory? _selectedCategory;
  final _amountCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _titleFocusNode = FocusNode();
  final _noteCtrl = TextEditingController();
  DateTime _date = DateTime.now();

  String? _amountError;
  String? _categoryError;
  String? _errorMessage;
  bool _isSaving = false;

  bool get _isEdit => widget.transactionToEdit != null;

  @override
  void initState() {
    super.initState();
    final editTx = widget.transactionToEdit;
    if (editTx != null) {
      _type = editTx.type;
      _amountCtrl.text = editTx.amount == editTx.amount.roundToDouble()
          ? editTx.amount.toInt().toString()
          : editTx.amount.toString();
      _titleCtrl.text = editTx.title;
      _noteCtrl.text = editTx.note;
      _date = editTx.date;
    } else {
      _type = widget.initialType;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    _titleFocusNode.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amountError = TransactionValidator.validateAmount(_amountCtrl.text);
    final categoryError = TransactionValidator.validateCategory(
      _selectedCategory?.id,
      _type,
    );

    setState(() {
      _amountError = amountError;
      _categoryError = categoryError;
      _errorMessage = null;
    });

    if (amountError != null || categoryError != null) return;

    final amount = TransactionValidator.parseAmount(_amountCtrl.text)!;

    setState(() => _isSaving = true);

    try {
      final notifier = ref.read(transactionListNotifierProvider.notifier);

      if (_isEdit) {
        final existing = widget.transactionToEdit!;
        final resolvedTitle = _titleCtrl.text.trim().isEmpty
            ? (_type == TxType.income
                ? 'Income'
                : (_selectedCategory?.name ?? 'Expense'))
            : _titleCtrl.text.trim();

        final updated = existing.copyWith(
          title: resolvedTitle,
          categoryId: _type == TxType.income ? 'income' : _selectedCategory!.id,
          amountMinorUnits: amount,
          type: _type,
          date: _date,
          note: _noteCtrl.text.trim(),
        );

        await notifier.updateTransaction(updated);
      } else {
        await notifier.addTransaction(
          type: _type,
          categoryId: _selectedCategory?.id,
          amountMinorUnits: amount,
          title: _titleCtrl.text,
          note: _noteCtrl.text,
          date: _date,
        );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEdit
                  ? AppStrings.transactionUpdated
                  : AppStrings.transactionSaved,
            ),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];

    if (_selectedCategory == null && categories.isNotEmpty) {
      if (_isEdit && widget.transactionToEdit!.categoryId != 'income') {
        _selectedCategory = categories.firstWhere(
          (c) => c.id == widget.transactionToEdit!.categoryId,
          orElse: () => categories.first,
        );
      } else {
        _selectedCategory = categories.first;
      }
    }

    final dialogTitle = _isEdit
        ? AppStrings.transactionEditTitle
        : (_type == TxType.income
            ? AppStrings.transactionAddIncomeTitle
            : AppStrings.transactionAddExpenseTitle);

    return AppBottomSheet(
      title: dialogTitle,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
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
                                  color: Theme.of(context).colorScheme.error,
                                  size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SegmentedButton<TxType>(
                        segments: const [
                          ButtonSegment(
                            value: TxType.expense,
                            label: Text(AppStrings.transactionExpense),
                            icon: Icon(Icons.arrow_downward),
                          ),
                          ButtonSegment(
                            value: TxType.income,
                            label: Text(AppStrings.transactionIncome),
                            icon: Icon(Icons.arrow_upward),
                          ),
                        ],
                        selected: {_type},
                        onSelectionChanged: _isSaving
                            ? null
                            : (s) {
                                setState(() {
                                  _type = s.first;
                                  _categoryError = null;
                                });
                              },
                      ),
                      const SizedBox(height: 14),
                      AmountKeypad(
                        controller: _amountCtrl,
                        label: AppStrings.transactionAmountRequired,
                        onAmountChanged: (_) {
                          if (_amountError != null) {
                            setState(() => _amountError = null);
                          }
                        },
                      ),
                      if (_amountError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _amountError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (_type == TxType.expense) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<BudgetCategory>(
                          initialValue: _selectedCategory,
                          decoration: InputDecoration(
                            labelText: AppStrings.transactionCategoryRequired,
                            errorText: _categoryError,
                          ),
                          items: categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Row(
                                    children: [
                                      Icon(c.icon, size: 18, color: c.color),
                                      const SizedBox(width: 8),
                                      Text(c.name),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _isSaving
                              ? null
                              : (v) {
                                  setState(() {
                                    _selectedCategory = v;
                                    _categoryError = null;
                                  });
                                },
                        ),
                      ],
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _titleCtrl,
                        builder: (context, value, child) => Semantics(
                          container: true,
                          explicitChildNodes: true,
                          textField: true,
                          label: AppStrings.transactionTitle,
                          value: value.text,
                          enabled: !_isSaving,
                          onTap:
                              _isSaving ? null : _titleFocusNode.requestFocus,
                          onSetText: _isSaving
                              ? null
                              : (text) {
                                  _titleCtrl.value = TextEditingValue(
                                    text: text,
                                    selection: TextSelection.collapsed(
                                      offset: text.length,
                                    ),
                                  );
                                },
                          child: ExcludeSemantics(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(minHeight: 48),
                              child: TextField(
                                controller: _titleCtrl,
                                focusNode: _titleFocusNode,
                                enabled: !_isSaving,
                                decoration: InputDecoration(
                                  labelText: AppStrings.transactionTitle,
                                  hintText: _type == TxType.income
                                      ? AppStrings.transactionIncomeTitleHint
                                      : AppStrings.transactionExpenseTitleHint,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      MergeSemantics(
                        child: SizedBox(
                          height: 48,
                          child: TextField(
                            controller: _noteCtrl,
                            enabled: !_isSaving,
                            decoration: const InputDecoration(
                              labelText: AppStrings.transactionNoteOptional,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Icon(Icons.calendar_month, size: 19),
                          Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: _isSaving
                                ? null
                                : () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _date,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2100),
                                    );
                                    if (picked != null) {
                                      setState(() => _date = picked);
                                    }
                                  },
                            child: const Text(AppStrings.transactionChangeDate),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _isSaving ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        child: const Text(AppStrings.cancel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSaving ? null : _submit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: AppDesignTokens.accentFill,
                          foregroundColor: AppDesignTokens.accentForeground,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppDesignTokens.accentForeground,
                                ),
                              )
                            : Text(_isEdit
                                ? AppStrings.saveChanges
                                : AppStrings.saveTransaction),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
