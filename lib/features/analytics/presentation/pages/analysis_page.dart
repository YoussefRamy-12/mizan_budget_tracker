import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/widgets/donut_painter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../budgets/presentation/providers/budget_providers.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/calculations/analytics_calculator.dart';
import '../providers/analytics_providers.dart';

class AnalysisPage extends ConsumerWidget {
  const AnalysisPage({
    super.key,
    required this.dark,
  });

  final bool dark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final income = ref.watch(monthIncomeProvider);
    final totalExpenses = ref.watch(monthExpensesProvider);
    final totalBudget = ref.watch(totalBudgetLimitProvider);
    final savingsRate = ref.watch(savingsRateProvider);
    final dailyAvg = ref.watch(dailyAverageExpenseProvider);
    final projectedSpend = ref.watch(projectedMonthlySpendProvider);
    final ranked = ref.watch(rankedCategoryExpensesProvider);
    final categoriesMap = ref.watch(categoriesMapProvider);
    final elapsed = AnalyticsCalculator.elapsedDays(month);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Budget analysis',
          subtitle: DateFormat('MMMM yyyy').format(month),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (ctx, c) => GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: c.maxWidth > 700 ? 3 : 1,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: c.maxWidth > 700 ? 1.7 : 2.4,
            children: [
              _buildAnalysisMetric(
                context,
                title: 'Savings rate',
                value: '${savingsRate.round()}%',
                color: savingsRate >= 20 ? AppColors.mint : AppColors.coral,
                subtitle: 'Recorded saving contributions ÷ income',
              ),
              _buildAnalysisMetric(
                context,
                title: 'Average daily spend',
                value: CurrencyFormatters.formatEgp(dailyAvg),
                color: AppColors.violet,
                subtitle: 'Based on $elapsed days',
              ),
              _buildAnalysisMetric(
                context,
                title: 'Projected monthly spend',
                value: CurrencyFormatters.formatEgp(projectedSpend),
                color: projectedSpend > totalBudget
                    ? AppColors.coral
                    : AppColors.mint,
                subtitle: 'At the current pace',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Spending by category',
                subtitle: 'Share of expenses',
              ),
              const SizedBox(height: 20),
              if (ranked.isEmpty)
                const EmptyState(
                  title: 'No expense data',
                  body: 'Add a few expenses to see your breakdown.',
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: CustomPaint(
                        painter: DonutPainter(
                          values: ranked.map((e) => e.value).toList(),
                          colors: ranked.map((e) {
                            return categoriesMap[e.key]?.color ??
                                AppColors.violet;
                          }).toList(),
                          track: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: .07),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                CurrencyFormatters.formatEgp(totalExpenses),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text(
                                'total spent',
                                style: TextStyle(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: ranked.take(7).map((e) {
                          final cat = categoriesMap[e.key];
                          final color = cat?.color ?? AppColors.violet;
                          final pct = totalExpenses <= 0
                              ? 0
                              : (e.value / totalExpenses * 100).round();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    cat?.name ?? 'Other',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  CurrencyFormatters.formatEgp(e.value),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Budget health', subtitle: ''),
              const SizedBox(height: 12),
              _buildInsight(
                icon: Icons.trending_up,
                title: 'Spending pace',
                description: projectedSpend > totalBudget
                    ? 'At this pace, you may exceed your total category budgets by ${CurrencyFormatters.formatEgp(projectedSpend - totalBudget)}.'
                    : 'Your projected spending is within your total category budgets.',
                color: projectedSpend > totalBudget
                    ? AppColors.coral
                    : AppColors.mint,
              ),
              _buildInsight(
                icon: Icons.savings_outlined,
                title: 'Savings',
                description: income <= 0
                    ? 'Add income to calculate your savings rate.'
                    : savingsRate >= 20
                        ? 'You directed ${savingsRate.round()}% of recorded income to savings and investments.'
                        : 'Your current savings rate is ${savingsRate.round()}%. Review your saving contributions and largest spending categories.',
                color: AppColors.violet,
              ),
              if (ranked.isNotEmpty)
                _buildInsight(
                  icon: Icons.local_fire_department_outlined,
                  title: 'Top spending category',
                  description:
                      '${categoriesMap[ranked.first.key]?.name ?? 'Other'} is your largest expense category at ${CurrencyFormatters.formatEgp(ranked.first.value)}.',
                  color: categoriesMap[ranked.first.key]?.color ??
                      AppColors.violet,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.violet),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Analysis is calculated from transactions saved on this device. Budget limits are category-based and can be edited in the Budgets tab.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisMetric(
    BuildContext context, {
    required String title,
    required String value,
    required Color color,
    required String subtitle,
  }) {
    return GlassCard(
      dark: dark,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 9),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsight({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
