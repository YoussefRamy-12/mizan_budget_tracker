import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/money/money_units.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../transactions/domain/entities/tx_type.dart';
import '../../domain/entities/recurring_rule.dart';
import '../../domain/services/recurrence_engine.dart';
import '../providers/recurring_providers.dart';

class RecurringPage extends ConsumerWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(recurringRulesProvider);
    final categories =
        ref.watch(categoryListNotifierProvider).valueOrNull ?? [];
    final today = dateOnly(ref.watch(recurringClockProvider)());
    const engine = RecurrenceEngine();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Recurring transactions',
                  style: Theme.of(context).textTheme.headlineSmall),
            ),
            FilledButton.icon(
              onPressed: () => _openForm(context, ref, categories),
              icon: const Icon(Icons.add),
              label: const Text('Add rule'),
            ),
          ],
        ),
        const SizedBox(height: AppDesignTokens.space2),
        Text(
          'Automatically add scheduled income and expenses when Mizan is open.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppDesignTokens.space4),
        rulesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(AppDesignTokens.space4),
              child: Text('Recurring rules could not be loaded: $error'),
            ),
          ),
          data: (rules) {
            if (rules.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppDesignTokens.space6),
                  child: Column(
                    children: [
                      Icon(Icons.event_repeat_outlined,
                          size: AppDesignTokens.space10,
                          color: Theme.of(context).colorScheme.secondary),
                      const SizedBox(height: AppDesignTokens.space3),
                      Text('No recurring rules yet',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: AppDesignTokens.space1),
                      const Text(
                          'Add a rule for bills, subscriptions, or regular income.'),
                    ],
                  ),
                ),
              );
            }
            return Column(
              children: rules.map((rule) {
                final nextDue = rule.isPaused
                    ? null
                    : engine.nextOccurrence(
                        rule,
                        after: _later(today, rule.lastPostedDate),
                      );
                final dueSoon = nextDue != null &&
                    !nextDue.isBefore(today) &&
                    !nextDue.isAfter(today.add(const Duration(days: 7)));
                return Card(
                  margin: const EdgeInsets.only(bottom: AppDesignTokens.space3),
                  child: Padding(
                    padding: const EdgeInsets.all(AppDesignTokens.space4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(rule.title,
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                            ),
                            if (rule.isPaused)
                              const Chip(label: Text('Paused'))
                            else if (dueSoon)
                              Chip(
                                avatar: const Icon(Icons.schedule, size: 16),
                                label: const Text('Due soon'),
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .tertiaryContainer,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppDesignTokens.space1),
                        Text(
                          CurrencyFormatters.formatMinorUnits(
                              rule.amountMinorUnits),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppDesignTokens.space2),
                        Text(
                          '${rule.type.name == 'income' ? 'Income' : 'Expense'} · '
                          '${_frequencyLabel(rule)} · '
                          '${nextDue == null ? (rule.isPaused ? 'Paused' : 'No further occurrences') : 'Next: ${DateFormat.yMMMd().format(nextDue)}'}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(height: AppDesignTokens.space2),
                        Wrap(
                          spacing: AppDesignTokens.space2,
                          children: [
                            TextButton.icon(
                              onPressed: () => ref
                                  .read(recurringRulesProvider.notifier)
                                  .setPaused(rule.id, !rule.isPaused),
                              icon: Icon(rule.isPaused
                                  ? Icons.play_arrow
                                  : Icons.pause),
                              label: Text(rule.isPaused ? 'Resume' : 'Pause'),
                            ),
                            TextButton.icon(
                              onPressed: () => _openForm(
                                context,
                                ref,
                                categories,
                                existing: rule,
                              ),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _confirmDelete(context, ref, rule),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Delete'),
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref,
    List<BudgetCategory> categories, {
    RecurringRule? existing,
  }) async {
    final rule = await showDialog<RecurringRule>(
      context: context,
      builder: (_) => _RecurringRuleDialog(
        categories: categories,
        existing: existing,
        today: dateOnly(ref.read(recurringClockProvider)()),
      ),
    );
    if (rule == null || !context.mounted) return;
    await ref.read(recurringRulesProvider.notifier).save(rule);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    RecurringRule rule,
  ) async {
    final deletePosted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete recurring rule?'),
        content: const Text(
          'Already-posted transactions will be kept unless you choose to delete them too.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Delete rule (keep transactions)'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete rule and transactions'),
          ),
        ],
      ),
    );
    if (deletePosted == null) return;
    await ref.read(recurringRulesProvider.notifier).delete(
          rule.id,
          deletePostedTransactions: deletePosted,
        );
  }

  static String _frequencyLabel(RecurringRule rule) {
    final every = rule.interval == 1 ? '' : 'Every ${rule.interval} ';
    final label = switch (rule.frequency) {
      RecurrenceFrequency.daily => 'day',
      RecurrenceFrequency.weekly => 'week',
      RecurrenceFrequency.monthly => 'month',
      RecurrenceFrequency.yearly => 'year',
    };
    return '$every$label${rule.interval == 1 ? 'ly' : 's'}';
  }

  static DateTime _later(DateTime a, DateTime b) =>
      dateOnly(a).isAfter(dateOnly(b)) ? dateOnly(a) : dateOnly(b);
}

class _RecurringRuleDialog extends StatefulWidget {
  const _RecurringRuleDialog({
    required this.categories,
    required this.today,
    this.existing,
  });

  final List<BudgetCategory> categories;
  final DateTime today;
  final RecurringRule? existing;

  @override
  State<_RecurringRuleDialog> createState() => _RecurringRuleDialogState();
}

class _RecurringRuleDialogState extends State<_RecurringRuleDialog> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late TxType _type;
  late String? _categoryId;
  late RecurrenceFrequency _frequency;
  late int _interval;
  late DateTime _startDate;
  DateTime? _endDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final rule = widget.existing;
    _title = TextEditingController(text: rule?.title ?? '');
    _amount = TextEditingController(
      text: rule == null ? '' : rule.amount.toStringAsFixed(2),
    );
    _note = TextEditingController(text: rule?.note ?? '');
    _type = rule?.type ?? TxType.expense;
    _categoryId = rule?.categoryId ??
        (widget.categories.isEmpty ? null : widget.categories.first.id);
    _frequency = rule?.frequency ?? RecurrenceFrequency.monthly;
    _interval = rule?.interval ?? 1;
    _startDate = rule?.startDate ?? widget.today;
    _endDate = rule?.endDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories = widget.categories;
    return AlertDialog(
      title: Text(widget.existing == null
          ? 'Add recurring rule'
          : 'Edit recurring rule'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (EGP)'),
              ),
              DropdownButtonFormField<TxType>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(
                      value: TxType.expense, child: Text('Expense')),
                  DropdownMenuItem(value: TxType.income, child: Text('Income')),
                ],
                onChanged: (value) => setState(() {
                  _type = value ?? TxType.expense;
                  _categoryId = _type == TxType.income
                      ? 'income'
                      : (availableCategories.isEmpty
                          ? null
                          : availableCategories.first.id);
                }),
              ),
              if (_type == TxType.expense)
                DropdownButtonFormField<String>(
                  value: _categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: availableCategories
                      .map((category) => DropdownMenuItem(
                            value: category.id,
                            child: Text(category.name),
                          ))
                      .toList(),
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
              DropdownButtonFormField<RecurrenceFrequency>(
                value: _frequency,
                decoration: const InputDecoration(labelText: 'Frequency'),
                items: RecurrenceFrequency.values
                    .map((frequency) => DropdownMenuItem(
                          value: frequency,
                          child: Text(frequency.name[0].toUpperCase() +
                              frequency.name.substring(1)),
                        ))
                    .toList(),
                onChanged: (value) =>
                    setState(() => _frequency = value ?? _frequency),
              ),
              DropdownButtonFormField<int>(
                value: _interval,
                decoration: const InputDecoration(labelText: 'Repeat every'),
                items: List.generate(12, (index) => index + 1)
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text('$value'),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => _interval = value ?? 1),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start date'),
                subtitle: Text(DateFormat.yMMMd().format(_startDate)),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final value = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (value != null) {
                    setState(() => _startDate = dateOnly(value));
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('End date (optional)'),
                subtitle: Text(_endDate == null
                    ? 'No end date'
                    : DateFormat.yMMMd().format(_endDate!)),
                trailing: IconButton(
                  icon: const Icon(Icons.calendar_today_outlined),
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      initialDate: _endDate ?? _startDate,
                      firstDate: _startDate,
                      lastDate: DateTime(2100),
                    );
                    if (value != null) {
                      setState(() => _endDate = dateOnly(value));
                    }
                  },
                ),
                onTap: () => setState(() => _endDate = null),
              ),
              TextField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppDesignTokens.space2),
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save rule'),
        ),
      ],
    );
  }

  void _save() {
    final title = _title.text.trim();
    int amountMinorUnits;
    try {
      amountMinorUnits = MoneyUnits.parseEgp(_amount.text);
    } catch (_) {
      setState(() => _error = 'Enter a valid amount greater than zero.');
      return;
    }
    if (title.isEmpty || amountMinorUnits <= 0) {
      setState(
          () => _error = 'Enter a title and a valid amount greater than zero.');
      return;
    }
    if (_type == TxType.expense && _categoryId == null) {
      setState(() => _error = 'Choose an expense category.');
      return;
    }
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      setState(() => _error = 'End date must be on or after the start date.');
      return;
    }
    final existing = widget.existing;
    final start = dateOnly(_startDate);
    Navigator.pop(
      context,
      RecurringRule(
        id: existing?.id ?? 'rule_${DateTime.now().microsecondsSinceEpoch}',
        type: _type,
        amountMinorUnits: amountMinorUnits,
        categoryId: _type == TxType.income ? 'income' : _categoryId!,
        title: title,
        note: _note.text.trim(),
        frequency: _frequency,
        interval: _interval,
        startDate: start,
        endDate: _endDate,
        isPaused: existing?.isPaused ?? false,
        lastPostedDate:
            existing?.lastPostedDate ?? start.subtract(const Duration(days: 1)),
      ),
    );
  }
}
