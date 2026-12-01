import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/entities/money_transaction.dart';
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
    final scheme = Theme.of(context).colorScheme;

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
            children: ['All', 'Expenses', 'Income'].map((filter) {
              return AppChip(
                label: filter,
                selected: currentFilter == filter,
                onSelected: (_) {
                  ref.read(transactionFilterProvider.notifier).state = filter;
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
              children: filtered.map((transaction) {
                return Dismissible(
                  key: ValueKey('swipe-${transaction.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                  onDismissed: (_) =>
                      _deleteTransaction(context, ref, transaction),
                  child: TransactionTile(
                    key: ValueKey(transaction.id),
                    transaction: transaction,
                    category: categoriesMap[transaction.categoryId],
                    showDate: true,
                    canEdit: true,
                    canDelete: true,
                    onEdit: () {
                      AddTransactionDialog.show(
                        context,
                        transactionToEdit: transaction,
                      );
                    },
                    onDelete: () =>
                        _deleteTransaction(context, ref, transaction),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Future<void> _deleteTransaction(
    BuildContext context,
    WidgetRef ref,
    MoneyTransaction transaction,
  ) async {
    try {
      await ref
          .read(transactionListNotifierProvider.notifier)
          .deleteTransaction(transaction.id);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Transaction "${transaction.title}" deleted'),
          duration: const Duration(seconds: 6),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await ref
                    .read(transactionListNotifierProvider.notifier)
                    .restoreTransaction(transaction);
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not restore transaction: $error'),
                    backgroundColor:
                        Theme.of(context).colorScheme.errorContainer,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete transaction: $error'),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
