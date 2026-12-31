import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../domain/calculations/safe_to_spend_calculator.dart';
import '../providers/safe_to_spend_providers.dart';

class SafeToSpendCard extends ConsumerWidget {
  const SafeToSpendCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(safeToSpendResultProvider);
    return result.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (value) => _SafeToSpendCardContent(result: value),
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
    );
  }
}

class _SafeToSpendCardContent extends StatelessWidget {
  const _SafeToSpendCardContent({required this.result});

  final SafeToSpendResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = switch (result.status) {
      SafeToSpendStatus.noBudget => colors.primary,
      SafeToSpendStatus.onTrack => colors.tertiary,
      SafeToSpendStatus.tight => colors.secondary,
      SafeToSpendStatus.overspent => colors.error,
    };
    final amount = result.safeToSpendToday < 0 ? 0 : result.safeToSpendToday;
    final daily = result.dailyAllowance < 0 ? 0 : result.dailyAllowance;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDesignTokens.space5),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusHero),
          onTap: result.status == SafeToSpendStatus.noBudget
              ? null
              : () => showSafeToSpendBreakdown(context, result),
          child: GlassCard(
            dark: dark,
            padding: const EdgeInsets.all(AppDesignTokens.space5),
            borderRadius: AppDesignTokens.radiusHero,
            child: Row(
              children: [
                Container(
                  width: AppDesignTokens.space1,
                  constraints: const BoxConstraints(
                      minHeight: AppDesignTokens.space8 * 2),
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius:
                        BorderRadius.circular(AppDesignTokens.radiusSmall),
                  ),
                ),
                const SizedBox(width: AppDesignTokens.space4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.status == SafeToSpendStatus.noBudget
                            ? AppStrings.safeToSpendSetupPrompt
                            : AppStrings.safeToSpendHeadline(
                                CurrencyFormatters.formatMinorUnits(amount),
                              ),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.onSurface,
                            ),
                      ),
                      const SizedBox(height: AppDesignTokens.space2),
                      Text(
                        result.status == SafeToSpendStatus.noBudget
                            ? AppStrings.safeToSpendNoBudgetDescription
                            : AppStrings.safeToSpendSummary(
                                CurrencyFormatters.formatMinorUnits(daily),
                                result.daysLeft,
                                CurrencyFormatters.formatMinorUnits(
                                  result.upcomingBillsTotal,
                                ),
                              ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                      if (result.status != SafeToSpendStatus.noBudget) ...[
                        const SizedBox(height: AppDesignTokens.space2),
                        Text(
                          _statusLabel(result.status),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: tint,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (result.status != SafeToSpendStatus.noBudget)
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _statusLabel(SafeToSpendStatus status) => switch (status) {
        SafeToSpendStatus.noBudget => AppStrings.safeToSpendNoBudgetStatus,
        SafeToSpendStatus.onTrack => AppStrings.safeToSpendOnTrack,
        SafeToSpendStatus.tight => AppStrings.safeToSpendTight,
        SafeToSpendStatus.overspent => AppStrings.safeToSpendOverspent,
      };
}

void showSafeToSpendBreakdown(BuildContext context, SafeToSpendResult result) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeToSpendBreakdownSheet(result: result),
  );
}

class SafeToSpendBreakdownSheet extends StatelessWidget {
  const SafeToSpendBreakdownSheet({super.key, required this.result});

  final SafeToSpendResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dateFormat = DateFormat('MMM d');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppDesignTokens.space5,
            AppDesignTokens.space2,
            AppDesignTokens.space5,
            AppDesignTokens.space6),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppStrings.safeToSpendBreakdown,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppDesignTokens.space4),
              _BreakdownRow(
                label: AppStrings.safeToSpendPool,
                value: result.spendablePool,
              ),
              _BreakdownRow(
                label: AppStrings.safeToSpendSpentSoFar,
                value: result.spentBeforeToday + result.spendingToday,
              ),
              _BreakdownRow(
                label: AppStrings.safeToSpendUpcomingBills,
                value: result.upcomingBillsTotal,
              ),
              _BreakdownRow(
                label: AppStrings.safeToSpendDaysLeft,
                text: result.daysLeft.toString(),
              ),
              if (result.buckets.isNotEmpty) ...[
                const SizedBox(height: AppDesignTokens.space4),
                Text(AppStrings.safeToSpendBucketRemaining,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: AppDesignTokens.space2),
                ...result.buckets.map((bucket) => Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: AppDesignTokens.space1),
                      child: Row(
                        children: [
                          Expanded(child: Text(bucket.name)),
                          Text(CurrencyFormatters.formatMinorUnits(
                              bucket.remainingMinorUnits)),
                        ],
                      ),
                    )),
              ],
              const SizedBox(height: AppDesignTokens.space4),
              Text(AppStrings.safeToSpendUpcomingBillList,
                  style: Theme.of(context).textTheme.titleSmall),
              if (result.upcomingBills.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppDesignTokens.space2),
                  child: Text(
                    AppStrings.safeToSpendNoUpcomingBills,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                )
              else
                ...result.upcomingBills.map((bill) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(bill.title),
                      subtitle: Text(dateFormat.format(bill.date)),
                      trailing: Text(
                        CurrencyFormatters.formatMinorUnits(
                            bill.amountMinorUnits),
                      ),
                    )),
            ],
          ),
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.label, this.value, this.text});

  final String label;
  final int? value;
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDesignTokens.space1),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(text ?? CurrencyFormatters.formatMinorUnits(value ?? 0)),
          ],
        ),
      );
}
