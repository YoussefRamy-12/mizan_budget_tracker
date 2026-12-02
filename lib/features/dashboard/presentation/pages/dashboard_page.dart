import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/expanded_if_wide.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../analytics/presentation/providers/analytics_providers.dart';
import '../../../budgets/domain/calculations/budget_calculator.dart';
import '../../../budgets/presentation/providers/budget_providers.dart';
import '../../../categories/presentation/dialogs/manage_categories_dialog.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import '../../../dashboard/domain/calculations/safe_to_spend_calculator.dart';
import '../../../data_protection/presentation/widgets/data_protection_banners.dart';
import '../../../onboarding/presentation/providers/quick_setup_providers.dart';
import '../../../transactions/presentation/dialogs/add_transaction_dialog.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../../transactions/presentation/widgets/transaction_tile.dart';
import '../widgets/quick_add_tile.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({
    super.key,
    required this.dark,
    required this.onNavigateToActivity,
    required this.transactionCount,
    required this.onOpenBackup,
  });

  final bool dark;
  final VoidCallback onNavigateToActivity;
  final int transactionCount;
  final VoidCallback onOpenBackup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    final monthTransactions = ref.watch(monthTransactionsProvider);
    final income = ref.watch(monthIncomeProvider);
    final expenses = ref.watch(monthExpensesProvider);
    final remaining = ref.watch(remainingBudgetProvider);
    final totalBudget = ref.watch(totalBudgetLimitProvider);
    final netCashFlow = ref.watch(netCashFlowProvider);
    final spentPct = ref.watch(budgetSpentPercentageProvider);
    final savingsRate = ref.watch(savingsRateProvider);
    final categoriesMap = ref.watch(categoriesMapProvider);
    final setupState = ref.watch(quickSetupStateProvider).valueOrNull;
    final selectedMonth = ref.watch(selectedMonthProvider);
    final safeToSpend = SafeToSpendCalculator.calculate(
      categories: categories,
      transactions: monthTransactions,
      plan: setupState?.settings['plan'] as Map<String, dynamic>?,
      selectedMonth: selectedMonth,
      today: DateTime.now(),
    );

    final recentSorted = [...monthTransactions]
      ..sort((a, b) => b.date.compareTo(a.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSafeToSpendCard(context, safeToSpend),
        const SizedBox(height: 12),
        DataProtectionBanners(
          transactionCount: transactionCount,
          onOpenBackup: onOpenBackup,
        ),
        const SizedBox(height: 12),
        _buildWelcome(context),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (ctx, c) => GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: c.maxWidth > 850
                ? 4
                : c.maxWidth > 520
                    ? 2
                    : 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: MediaQuery.textScalerOf(ctx).scale(1) >= 1.5
                ? .75
                : (c.maxWidth > 850 ? 1.55 : 1.35),
            children: [
              _buildMetricCard(
                context,
                title: 'Total income',
                value: CurrencyFormatters.formatEgp(income),
                icon: Icons.south_west_rounded,
                color: Theme.of(context).colorScheme.primary,
                caption: 'This month',
              ),
              _buildMetricCard(
                context,
                title: 'Total expenses',
                value: CurrencyFormatters.formatEgp(expenses),
                icon: Icons.north_east_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                caption: 'This month',
              ),
              _buildMetricCard(
                context,
                title: 'Budget remaining',
                value: CurrencyFormatters.formatEgp(remaining),
                icon: Icons.account_balance_wallet_outlined,
                color: Theme.of(context).colorScheme.primary,
                caption: 'Across categories',
              ),
              _buildMetricCard(
                context,
                title: 'Net cash flow',
                value: CurrencyFormatters.formatEgp(netCashFlow),
                icon: Icons.show_chart_rounded,
                color: netCashFlow >= 0
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
                caption: 'Income − expenses',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        SectionHeader(
          title: 'Quick add',
          subtitle: 'Track a small expense in seconds',
          trailing: Semantics(
            container: true,
            explicitChildNodes: true,
            button: true,
            label: 'Edit',
            onTap: () => ManageCategoriesDialog.show(context),
            child: ExcludeSemantics(
              child: SizedBox(
                height: 48,
                child: TextButton.icon(
                  onPressed: () => ManageCategoriesDialog.show(context),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.tune, size: 17),
                  label: const Text('Edit'),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (ctx, c) => GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: c.maxWidth > 850
                ? 7
                : c.maxWidth > 520
                    ? 4
                    : 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio:
                MediaQuery.textScalerOf(ctx).scale(1) >= 1.5 ? .58 : .65,
            children: categories
                .take(14)
                .map((cat) => QuickAddTile(category: cat, dark: dark))
                .toList(),
          ),
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (ctx, c) {
            final isWide = c.maxWidth > 760;
            return Flex(
              direction: isWide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExpandedIfWide(
                  wide: isWide,
                  child: GlassCard(
                    dark: dark,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Monthly budget',
                          subtitle:
                              '${expenses.toStringAsFixed(0)} of ${totalBudget.toStringAsFixed(0)} EGP',
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: LinearProgressIndicator(
                            value: spentPct,
                            minHeight: 11,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: .08),
                            color: spentPct > .9
                                ? Theme.of(context).colorScheme.error
                                : Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              '${(spentPct * 100).round()}% used',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${CurrencyFormatters.formatEgp(remaining)} left',
                              style: TextStyle(
                                color: remaining < 0
                                    ? Theme.of(context).colorScheme.error
                                    : Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        ...categories.take(4).map((cat) {
                          final used =
                              BudgetCalculator.calculateCategoryExpenses(
                                  monthTransactions, cat.id);
                          final pct =
                              BudgetCalculator.calculateCategorySpentPercentage(
                                  cat.monthlyLimit, used);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: .17),
                                  child: Icon(cat.icon,
                                      size: 17,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cat.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 5),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: pct,
                                          minHeight: 5,
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: .07),
                                          color: pct > .9
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .error
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  CurrencyFormatters.formatEgp(used),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                if (isWide)
                  const SizedBox(width: 16)
                else
                  const SizedBox(height: 16),
                ExpandedIfWide(
                  wide: isWide,
                  child: GlassCard(
                    dark: dark,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                            title: 'Recent activity', subtitle: ''),
                        const SizedBox(height: 10),
                        if (monthTransactions.isEmpty)
                          const EmptyState(
                            title: AppStrings.dashboardEmptyTitle,
                            body: AppStrings.dashboardEmptyBody,
                          )
                        else
                          ...recentSorted.take(5).map(
                                (t) => TransactionTile(
                                  transaction: t,
                                  category: categoriesMap[t.categoryId],
                                  compact: true,
                                  canEdit: true,
                                  onEdit: () {
                                    AddTransactionDialog.show(
                                      context,
                                      transactionToEdit: t,
                                    );
                                  },
                                ),
                              ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: onNavigateToActivity,
                            child: const Text('View all activity →'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppDesignTokens.darkAccentText.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.lightbulb_outline,
                    color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'A little awareness goes a long way',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      expenses == 0
                          ? 'Log everyday spending to unlock useful insights.'
                          : 'Your savings rate this month is ${income <= 0 ? 0 : savingsRate.round()}%. Small purchases count too.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSafeToSpendCard(
    BuildContext context,
    SafeToSpendResult result,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final hasAmount = result.hasAmount;
    return GlassCard(
      dark: dark,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppDesignTokens.accentFill.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(15),
            ),
            child:
                Icon(Icons.savings_outlined, color: scheme.primary, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Safe to spend today',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                if (hasAmount)
                  Text(
                    CurrencyFormatters.formatMinorUnits(
                        result.amountMinorUnits!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()]),
                  )
                else
                  Text(result.label,
                      style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                if (result.remainingDays != null) ...[
                  const SizedBox(height: 3),
                  Text('${result.remainingDays} days including today',
                      style: TextStyle(
                          color: scheme.onSurfaceVariant, fontSize: 12)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcome(BuildContext context) {
    final isWideScreen = MediaQuery.of(context).size.width > 600;

    return GlassCard(
      dark: dark,
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR MONEY, IN FOCUS',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Make every pound count.',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'A clear view of your spending starts with the small things.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => AddTransactionDialog.show(
                        context,
                        initialType: TxType.expense,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add expense'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppDesignTokens.accentFill,
                        foregroundColor: AppDesignTokens.accentForeground,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => AddTransactionDialog.show(
                        context,
                        initialType: TxType.income,
                      ),
                      icon: const Icon(Icons.south_west, size: 18),
                      label: const Text('Add income'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isWideScreen) ...[
            const SizedBox(width: 20),
            Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppDesignTokens.accentFill,
                    AppDesignTokens.darkAccentText
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppDesignTokens.accentFill.withValues(alpha: .25),
                    blurRadius: 25,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.savings_outlined,
                size: 55,
                color: AppDesignTokens.accentForeground,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required String caption,
  }) {
    return GlassCard(
      dark: dark,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const Spacer(),
              Icon(
                Icons.more_horiz,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 19,
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
