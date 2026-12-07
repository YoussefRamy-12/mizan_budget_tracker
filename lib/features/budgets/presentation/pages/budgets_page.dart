import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../categories/presentation/dialogs/manage_categories_dialog.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/calculations/budget_calculator.dart';
import '../../../dashboard/presentation/widgets/pace_indicator.dart';
import '../dialogs/edit_budget_dialog.dart';
import '../providers/budget_providers.dart';

class BudgetsPage extends ConsumerWidget {
  const BudgetsPage({
    super.key,
    required this.dark,
    this.onOpenRecurringBills,
  });

  final bool dark;
  final VoidCallback? onOpenRecurringBills;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    final monthTransactions = ref.watch(monthTransactionsProvider);
    final totalBudget = ref.watch(totalBudgetLimitProvider);
    final expenses = ref.watch(monthExpensesProvider);
    final spentPct = ref.watch(budgetSpentPercentageProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Monthly budgets',
          subtitle: 'Set limits that work for you',
          trailing: TextButton.icon(
            onPressed: () => ManageCategoriesDialog.show(context),
            icon: const Icon(Icons.tune, size: 17),
            label: const Text('Categories'),
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          dark: dark,
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              key: const ValueKey('recurring-bills-entry'),
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text(AppStrings.recurringBillsEntry),
              subtitle: const Text(AppStrings.recurringBillsDescription),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenRecurringBills,
            ),
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total category budgets',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                CurrencyFormatters.formatEgp(totalBudget),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Spent ${CurrencyFormatters.formatEgp(expenses)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${totalBudget <= 0 ? 0 : (expenses / totalBudget * 100).round()}% used',
                    style: const TextStyle(
                      color: AppColors.violet,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: spentPct,
                  minHeight: 10,
                  color: expenses > totalBudget
                      ? AppColors.coral
                      : AppColors.violet,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: .08),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...categories.map((cat) {
          final used = BudgetCalculator.calculateCategoryExpenses(
              monthTransactions, cat.id);
          final pct = BudgetCalculator.calculateCategorySpentPercentage(
              cat.monthlyLimit, used);
          final over =
              BudgetCalculator.isCategoryOverBudget(cat.monthlyLimit, used);

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassCard(
              dark: dark,
              padding: const EdgeInsets.all(17),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: cat.color.withValues(alpha: .17),
                    child: Icon(cat.icon, color: cat.color),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (over)
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.coral,
                                size: 18,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${CurrencyFormatters.formatEgp(used)} spent of ${CurrencyFormatters.formatEgp(cat.monthlyLimit)}',
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 9),
                        CategoryPaceIndicator(
                          categoryId: cat.id,
                          fallback: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: pct,
                              minHeight: 7,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: .07),
                              color: over ? AppColors.coral : cat.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'Edit monthly limit',
                    onPressed: () => EditBudgetDialog.show(context, cat),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
