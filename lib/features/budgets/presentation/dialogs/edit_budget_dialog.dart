import 'package:flutter/material.dart';
import '../../../../core/money/money_units.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';

class EditBudgetDialog extends ConsumerStatefulWidget {
  const EditBudgetDialog({
    super.key,
    required this.category,
  });

  final BudgetCategory category;

  static Future<void> show(BuildContext context, BudgetCategory category) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => EditBudgetDialog(category: category),
    );
  }

  @override
  ConsumerState<EditBudgetDialog> createState() => _EditBudgetDialogState();
}

class _EditBudgetDialogState extends ConsumerState<EditBudgetDialog> {
  int? _parseLimit(String input) {
    try {
      return MoneyUnits.parseEgp(input);
    } catch (_) {
      return null;
    }
  }

  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.category.monthlyLimit.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.category.name} budget'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Monthly limit',
          prefixText: 'EGP ',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final int? value = _parseLimit(_ctrl.text);
            if (value == null || value < 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Enter a valid non-negative budget.')),
              );
              return;
            }
            try {
              await ref
                  .read(categoryListNotifierProvider.notifier)
                  .updateLimit(widget.category.id, value);
              if (context.mounted) Navigator.pop(context);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not save budget: $error')),
                );
              }
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
