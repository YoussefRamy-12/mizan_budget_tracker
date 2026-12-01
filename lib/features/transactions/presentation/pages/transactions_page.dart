import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../dialogs/add_transaction_dialog.dart';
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
          trailing: IconButton(
            tooltip: 'Add transaction',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            onPressed: () => AddTransactionDialog.show(context),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          dark: dark,
          padding: const EdgeInsets.all(5),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.spaceEvenly,
            children: ['All', 'Expenses', 'Income'].map((f) {
              final isSelected = currentFilter == f;
              return AppChip(
                label: f,
                selected: isSelected,
                onSelected: (_) {
                  ref.read(transactionFilterProvider.notifier).state = f;
                },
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
                            backgroundColor: AppDesignTokens.warningFill,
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
                                        backgroundColor: AppDesignTokens.warningFill,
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
                            backgroundColor: AppDesignTokens.warningFill,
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
