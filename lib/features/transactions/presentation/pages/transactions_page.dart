import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../dialogs/add_transaction_dialog.dart';
import '../dialogs/quick_add_sheet.dart';
import '../dialogs/csv_export_dialog.dart';
import '../providers/transaction_providers.dart';
import '../widgets/transaction_tile.dart';

class TransactionsPage extends ConsumerWidget {
  const TransactionsPage({
    super.key,
    required this.dark,
  });

  final bool dark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtered = ref.watch(filteredTransactionsProvider);
    final currentFilter = ref.watch(transactionFilterProvider);
    final categoriesMap = ref.watch(categoriesMapProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Your activity',
          subtitle: '${filtered.length} transactions',
          trailing: Wrap(
            spacing: AppDesignTokens.space2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => CsvExportDialog.show(context),
                icon: const Icon(Icons.download_outlined),
                label: const Text(AppStrings.exportCsv),
              ),
              IconButton(
                onPressed: () => QuickAddSheet.show(context),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(5),
          child: Row(
            children: ['All', 'Expenses', 'Income'].map((f) {
              final isSelected = currentFilter == f;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: ChoiceChip(
                    label: Center(child: Text(f)),
                    selected: isSelected,
                    onSelected: (_) {
                      ref.read(transactionFilterProvider.notifier).state = f;
                    },
                    showCheckmark: false,
                    selectedColor: AppColors.violet.withValues(alpha: .18),
                    side: BorderSide.none,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          GlassCard(
            dark: dark,
            padding: const EdgeInsets.all(30),
            child: const EmptyState(
              title: 'Nothing here yet',
              body: 'Your transactions will appear here.',
            ),
          )
        else
          GlassCard(
            dark: dark,
            padding: const EdgeInsets.all(8),
            child: Column(
              children: filtered.map((t) {
                return TransactionTile(
                  key: ValueKey(t.id),
                  transaction: t,
                  category: categoriesMap[t.categoryId],
                  showDate: true,
                  canEdit: true,
                  canDelete: true,
                  onEdit: () {
                    AddTransactionDialog.show(
                      context,
                      transactionToEdit: t,
                    );
                  },
                  onDelete: () async {
                    try {
                      await ref
                          .read(transactionListNotifierProvider.notifier)
                          .deleteTransaction(t.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Transaction "${t.title}" deleted'),
                            duration: const Duration(seconds: 6),
                            backgroundColor: AppColors.coral,
                            behavior: SnackBarBehavior.floating,
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(transactionListNotifierProvider
                                          .notifier)
                                      .restoreTransaction(t);
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not restore transaction: $error',
                                        ),
                                        backgroundColor: AppColors.coral,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to delete transaction: $e'),
                            backgroundColor: AppColors.coral,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}
