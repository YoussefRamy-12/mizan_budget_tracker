import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/presentation/providers/storage_providers.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../budget_plan/domain/services/budget_plan_recalculator.dart';
import '../pages/quick_setup_page.dart';
import '../quick_setup_strings.dart';

abstract final class BudgetPlanManagementDialog {
  static Future<void> show(BuildContext context, WidgetRef ref) async {
    final stored = await ref.read(budgetStorageDataSourceProvider).loadState();
    final categoriesById = {
      for (final category in stored.categories) category.id: category,
    };
    final plan = stored.settings['plan'];
    final buckets = <Map<String, dynamic>>[];
    if (plan is Map && plan['buckets'] is List) {
      for (final item in plan['buckets'] as List) {
        if (item is! Map) continue;
        final bucket = Map<String, dynamic>.from(item);
        final ids =
            (bucket['categoryIds'] as List? ?? const []).whereType<String>();
        final categoryRows = ids.map((id) {
          final category = categoriesById[id];
          return {
            if (category != null) 'id': category.id,
            'name': category?.name ??
                bucket['name'] ??
                QuickSetupStrings.categoryFallback,
            'amountMinor': category?.monthlyLimitMinorUnits ?? 0,
          };
        }).toList();
        buckets.add({
          'id': bucket['id'] as String? ?? 'bucket_${buckets.length}',
          'name': bucket['name'] as String? ?? QuickSetupStrings.bucketFallback,
          'percentage': bucket['percentage'] as int? ?? 1,
          'type': bucket['type'] as String? ?? 'spending',
          'categories': categoryRows.isEmpty
              ? [
                  {'name': bucket['name'] ?? 'Category', 'amountMinor': 0}
                ]
              : categoryRows,
        });
      }
    }
    if (buckets.isEmpty) {
      buckets.addAll([
        {
          'id': 'needs',
          'name': 'Needs',
          'percentage': 50,
          'type': 'spending',
          'categories': [
            {'name': 'Needs', 'amountMinor': 0}
          ]
        },
        {
          'id': 'wants',
          'name': 'Wants',
          'percentage': 30,
          'type': 'spending',
          'categories': [
            {'name': 'Wants', 'amountMinor': 0}
          ]
        },
        {
          'id': 'savings',
          'name': 'Savings',
          'percentage': 20,
          'type': 'saving',
          'categories': [
            {'name': 'Savings', 'amountMinor': 0}
          ]
        },
      ]);
    }
    final draft = {
      'step': 0,
      'planName': plan is Map
          ? plan['name'] ?? QuickSetupStrings.customPlanName
          : QuickSetupStrings.template503020,
      'income': ((stored.settings['monthlyIncomeMinor'] as int? ?? 0) / 100)
          .toStringAsFixed(2),
      'buckets': buckets,
    };
    if (!context.mounted) return;

    final mode = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(QuickSetupStrings.managementTitle),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  '${QuickSetupStrings.currentPlan}: ${plan is Map ? plan['name'] ?? QuickSetupStrings.notSet : 'Not set'}'),
              const SizedBox(height: 8),
              Text(
                  '${QuickSetupStrings.existingCategories}: ${stored.categories.length}'),
              Text(
                  '${QuickSetupStrings.savedTransactions}: ${stored.transactions.length}'),
              const SizedBox(height: 12),
              const Text(QuickSetupStrings.chooseApplyMode),
              const SizedBox(height: 10),
              const Text(
                  '${QuickSetupStrings.mergeExplanation} ${QuickSetupStrings.replaceExplanation}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, null),
            child: const Text(QuickSetupStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'recalculate'),
            child: const Text(QuickSetupStrings.recalculateLimits),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, 'merge'),
            child: const Text(QuickSetupStrings.mergeTitle),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'replace'),
            child: const Text(QuickSetupStrings.replaceTitle),
          ),
        ],
      ),
    );
    if (mode == null || !context.mounted) return;
    if (mode == 'recalculate') {
      try {
        final service = BudgetPlanRecalculator(
          ref.read(budgetStorageDataSourceProvider),
        );
        final changes = await service.preview();
        if (!context.mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text(QuickSetupStrings.recalculatePreviewTitle),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(QuickSetupStrings.recalculateDescription),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: SingleChildScrollView(
                      child: Column(
                        children: changes
                            .map((change) => ListTile(
                                  title: Text(change.categoryName),
                                  subtitle: Text(
                                    '${QuickSetupStrings.oldLimit}: EGP ${(change.oldLimitMinor / 100).toStringAsFixed(2)}',
                                  ),
                                  trailing: Text(
                                    '${QuickSetupStrings.newLimit}: EGP ${(change.newLimitMinor / 100).toStringAsFixed(2)}',
                                    textAlign: TextAlign.end,
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text(QuickSetupStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text(QuickSetupStrings.confirmRecalculate),
              ),
            ],
          ),
        );
        if (confirmed == true && context.mounted) {
          await service.apply();
          ref.invalidate(categoryListNotifierProvider);
          ref.read(localCategoryChangesProvider.notifier).state++;
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(QuickSetupStrings.limitsUpdated)),
            );
          }
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content:
                    Text('${QuickSetupStrings.noPlanToRecalculate} $error')),
          );
        }
      }
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => QuickSetupPage(
        settings: {...stored.settings, 'draft': draft},
        replaceExisting: mode == 'replace',
      ),
    ));
  }
}
