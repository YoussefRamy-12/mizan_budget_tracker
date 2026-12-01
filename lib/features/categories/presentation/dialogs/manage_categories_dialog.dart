import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/money/money_units.dart';
import '../../domain/entities/budget_category.dart';
import '../providers/category_providers.dart';

class ManageCategoriesDialog extends ConsumerWidget {
  int? _parseLimit(String input) {
    try { return MoneyUnits.parseEgp(input); } catch (_) { return null; }
  }
  const ManageCategoriesDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => const ManageCategoriesDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];

    return AlertDialog(
      title: const Text('Manage categories'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: categories.map((c) {
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: c.color.withValues(alpha: .18),
                      child: Icon(c.icon, color: c.color),
                    ),
                    title: Text(c.name),
                    subtitle: Text(
                        'Budget: ${CurrencyFormatters.formatEgp(c.monthlyLimit)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showEditCategoryDialog(context, ref, c),
                    ),
                  );
                }).toList(),
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  _showNewCategoryDialog(context, ref, categories.length),
              icon: const Icon(Icons.add),
              label: const Text('Add category'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Future<void> _showEditCategoryDialog(
    BuildContext context,
    WidgetRef ref,
    BudgetCategory category,
  ) async {
    final nameCtrl = TextEditingController(text: category.name);
    final limitCtrl = TextEditingController(
      text: category.monthlyLimit.toStringAsFixed(2),
    );

    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Edit category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Monthly budget'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final int? limit = _parseLimit(limitCtrl.text);
              if (nameCtrl.text.trim().isNotEmpty) {
                final updated = category.copyWith(
                  name: nameCtrl.text.trim(),
                  monthlyLimitMinorUnits: (limit != null && limit >= 0)
                      ? limit
                      : category.monthlyLimitMinorUnits,
                );
                ref
                    .read(categoryListNotifierProvider.notifier)
                    .updateCategory(updated);
              }
              Navigator.pop(d);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showNewCategoryDialog(
    BuildContext context,
    WidgetRef ref,
    int existingCount,
  ) async {
    final nameCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Category name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                const palette = AppColors.categoryPalette;
                final newCategory = BudgetCategory(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  name: nameCtrl.text.trim(),
                  iconCode: Icons.category.codePoint,
                  colorValue: palette[existingCount % palette.length],
                  monthlyLimit: 0,
                );
                ref
                    .read(categoryListNotifierProvider.notifier)
                    .addCategory(newCategory);
              }
              Navigator.pop(d);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}
