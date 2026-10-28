import 'package:flutter/material.dart';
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
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.category.monthlyLimit.toStringAsFixed(0),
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
          onPressed: () {
            final value = double.tryParse(_ctrl.text);
            if (value != null && value >= 0) {
              ref
                  .read(categoryListNotifierProvider.notifier)
                  .updateLimit(widget.category.id, value);
            }
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
