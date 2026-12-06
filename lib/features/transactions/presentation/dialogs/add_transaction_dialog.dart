import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../dashboard/presentation/providers/safe_to_spend_providers.dart';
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
    this.initialAmountText,
    this.initialNote = '',
    this.initialDate,
  });

  final TxType initialType;
  final MoneyTransaction? transactionToEdit;
  final String? initialAmountText;
  final String initialNote;
  final DateTime? initialDate;

  static Future<void> show(
    BuildContext context, {
    TxType initialType = TxType.expense,
    MoneyTransaction? transactionToEdit,
    String? initialAmountText,
    String initialNote = '',
    DateTime? initialDate,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AddTransactionDialog(
        initialType: initialType,
        transactionToEdit: transactionToEdit,
        initialAmountText: initialAmountText,
        initialNote: initialNote,
        initialDate: initialDate,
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
  final _noteCtrl = TextEditingController();
  late DateTime _date;

  String? _amountError;
  String? _categoryError;
  String? _errorMessage;
  bool _isSaving = false;

  bool get _isEdit => widget.transactionToEdit != null;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate ?? ref.read(safeToSpendClockProvider)();
    _amountCtrl.text = widget.initialAmountText ?? '';
    _noteCtrl.text = widget.initialNote;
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
                  ? 'Transaction updated successfully'
                  : 'Transaction saved successfully',
            ),
            backgroundColor: AppColors.mint,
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
        ? 'Edit transaction'
        : (_type == TxType.income ? 'Add income' : 'Add expense');

    return AlertDialog(
      title: Text(dialogTitle),
      content: SizedBox(
        width: 420,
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
                    color: AppColors.coral.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.coral.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.coral, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: AppColors.coral,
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
                    label: Text('Expense'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                  ButtonSegment(
                    value: TxType.income,
                    label: Text('Income'),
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
              TextField(
                controller: _amountCtrl,
                enabled: !_isSaving,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  if (_amountError != null) {
                    setState(() => _amountError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Amount *',
                  prefixText: 'EGP ',
                  errorText: _amountError,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                enabled: !_isSaving,
                decoration: InputDecoration(
                  labelText: 'Title',
                  hintText: _type == TxType.income
                      ? 'e.g. Monthly salary or freelance'
                      : 'e.g. Groceries or dinner',
                ),
              ),
              if (_type == TxType.expense) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<BudgetCategory>(
                  initialValue: _selectedCategory,
                  decoration: InputDecoration(
                    labelText: 'Category *',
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
              const SizedBox(height: 12),
              TextField(
                controller: _noteCtrl,
                enabled: !_isSaving,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.calendar_month, size: 19),
                  const SizedBox(width: 8),
                  Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                  const Spacer(),
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) setState(() => _date = picked);
                          },
                    child: const Text('Change date'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.violet,
            foregroundColor: Colors.white,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isEdit ? 'Save changes' : 'Save transaction'),
        ),
      ],
    );
  }
}
