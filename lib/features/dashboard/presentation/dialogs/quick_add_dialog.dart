import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import '../../../transactions/domain/validation/transaction_validator.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';

class QuickAddDialog extends ConsumerStatefulWidget {
  const QuickAddDialog({
    super.key,
    required this.category,
  });

  final BudgetCategory category;

  static Future<void> show(BuildContext context, BudgetCategory category) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => QuickAddDialog(category: category),
    );
  }

  @override
  ConsumerState<QuickAddDialog> createState() => _QuickAddDialogState();
}

class _QuickAddDialogState extends ConsumerState<QuickAddDialog> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String? _amountError;
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amountError = TransactionValidator.validateAmount(_amountCtrl.text);

    setState(() {
      _amountError = amountError;
      _errorMessage = null;
    });

    if (amountError != null) return;

    final value = TransactionValidator.parseAmount(_amountCtrl.text)!;

    setState(() => _isSaving = true);

    try {
      final cat = widget.category;
      await ref.read(transactionListNotifierProvider.notifier).addTransaction(
            type: TxType.expense,
            categoryId: cat.id,
            amountMinorUnits: value,
            title: _noteCtrl.text.trim().isEmpty
                ? cat.name
                : _noteCtrl.text.trim(),
            note: _noteCtrl.text.trim(),
          );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Expense of ${CurrencyFormatters.formatMinorUnits(value)} added for ${cat.name}'),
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
    final cat = widget.category;

    return AlertDialog(
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: cat.color.withValues(alpha: .18),
            child: Icon(cat.icon, color: cat.color),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(cat.name)),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
            Text(
              'How much did you spend?',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              enabled: !_isSaving,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) {
                if (_amountError != null) {
                  setState(() => _amountError = null);
                }
              },
              decoration: InputDecoration(
                prefixText: 'EGP ',
                hintText: '0.00',
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [100, 200, 500].map((v) {
                return ActionChip(
                  label: Text('$v'),
                  onPressed: _isSaving
                      ? null
                      : () {
                          setState(() {
                            _amountCtrl.text = '$v';
                            _amountError = null;
                          });
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              enabled: !_isSaving,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'e.g. iced latte',
              ),
            ),
          ],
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
              : const Text('Save expense'),
        ),
      ],
    );
  }
}
