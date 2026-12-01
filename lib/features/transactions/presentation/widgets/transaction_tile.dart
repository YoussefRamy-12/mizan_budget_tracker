import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/formatting/currency_formatters.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../domain/entities/money_transaction.dart';
import '../../domain/entities/tx_type.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.category,
    this.compact = false,
    this.showDate = false,
    this.canEdit = false,
    this.canDelete = false,
    this.onEdit,
    this.onDelete,
  });

  final MoneyTransaction transaction;
  final BudgetCategory? category;
  final bool compact;
  final bool showDate;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  Future<void> _showDeleteConfirmation(
      BuildContext context, Color color) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Are you sure you want to delete this transaction? You can undo this for a few seconds after deleting.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outline
                      .withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: color.withValues(alpha: .18),
                    child: Icon(
                      transaction.type == TxType.income
                          ? Icons.south_west
                          : (category?.icon ?? Icons.category),
                      color: color,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          DateFormat('d MMM yyyy').format(transaction.date),
                          style: TextStyle(
                            fontSize: 11,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${transaction.type == TxType.income ? '+' : '−'} ${CurrencyFormatters.formatEgp(transaction.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: transaction.type == TxType.income
                          ? AppColors.mint
                          : AppColors.coral,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onDelete?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = transaction.type == TxType.income
        ? AppColors.mint
        : (category?.color ?? AppColors.violet);

    final showMenu = canEdit || canDelete;

    return InkWell(
      onTap: canEdit ? onEdit : null,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 0 : 8,
          vertical: compact ? 7 : 5,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: compact ? 18 : 21,
              backgroundColor: color.withValues(alpha: .15),
              child: Icon(
                transaction.type == TxType.income
                    ? Icons.south_west
                    : (category?.icon ?? Icons.category),
                color: color,
                size: compact ? 18 : 20,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 13 : 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${transaction.type == TxType.income ? 'Income' : (category?.name ?? 'Expense')}${showDate ? ' · ${DateFormat('d MMM yyyy').format(transaction.date)}' : ''}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${transaction.type == TxType.income ? '+' : '−'} ${CurrencyFormatters.formatEgp(transaction.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: compact ? 12 : 13,
                color: transaction.type == TxType.income
                    ? AppColors.mint
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (showMenu)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 19),
                onSelected: (v) {
                  if (v == 'edit') {
                    onEdit?.call();
                  } else if (v == 'delete') {
                    _showDeleteConfirmation(context, color);
                  }
                },
                itemBuilder: (_) => [
                  if (canEdit)
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Edit transaction'),
                        ],
                      ),
                    ),
                  if (canDelete)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              size: 18, color: AppColors.coral),
                          SizedBox(width: 8),
                          Text(
                            'Delete transaction',
                            style: TextStyle(color: AppColors.coral),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
