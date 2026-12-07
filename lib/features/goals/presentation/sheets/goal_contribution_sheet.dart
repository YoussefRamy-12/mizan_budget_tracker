import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/currency_formatters.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/services/quick_add_amount_parser.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/entities/goal.dart';
import '../../domain/services/goal_calculator.dart';
import '../providers/goal_providers.dart';

class GoalContributionSheet extends ConsumerStatefulWidget {
  const GoalContributionSheet({
    super.key,
    required this.progress,
  });

  final GoalProgress progress;

  static Future<MoneyTransaction?> show(
    BuildContext context,
    GoalProgress progress,
  ) {
    return showModalBottomSheet<MoneyTransaction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GoalContributionSheet(
        progress: progress,
      ),
    );
  }

  @override
  ConsumerState<GoalContributionSheet> createState() =>
      _GoalContributionSheetState();
}

class _GoalContributionSheetState extends ConsumerState<GoalContributionSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  late DateTime _date;
  String? _amountError;
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = dateOnly(ref.read(goalClockProvider)());
    _date = now;
    final suggested = widget.progress.suggestedMonthlyPiastres;
    if (suggested != null && suggested > 0) {
      _amountController.text = (suggested ~/ 100).toString() +
          (suggested % 100 == 0
              ? ''
              : '.${(suggested % 100).toString().padLeft(2, '0')}');
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String? _validateAmount() {
    if (_amountController.text.trim().isEmpty) {
      return AppStrings.goalAmountRequired;
    }
    try {
      QuickAddAmountParser.parse(_amountController.text);
      return null;
    } on FormatException catch (error) {
      return error.message.contains('EGP 1,000,000')
          ? AppStrings.goalAmountTooLarge
          : AppStrings.goalAmountInvalid;
    }
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() => _date = dateOnly(selected));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final error = _validateAmount();
    if (error != null) {
      setState(() {
        _amountError = error;
        _saveError = null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _amountError = null;
      _saveError = null;
    });
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    try {
      final transaction = await ref
          .read(goalRepositoryProvider)
          .addContribution(
            goalId: widget.progress.goal.id,
            amountPiastres: QuickAddAmountParser.parse(_amountController.text),
            date: _date,
            note: _noteController.text.trim(),
            transactionId: id,
          );
      ref.invalidate(allGoalProgressProvider);
      ref.invalidate(transactionListNotifierProvider);
      if (mounted) Navigator.of(context).pop(transaction);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = AppStrings.goalContributionSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggested = widget.progress.suggestedMonthlyPiastres;
    final colors = Theme.of(context).colorScheme;
    return AnimatedPadding(
      duration: AppDesignTokens.durationFast,
      curve: AppDesignTokens.curveStandard,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height *
                  AppDesignTokens.sheetMaxHeightFactor,
            ),
            child: Material(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppDesignTokens.radiusHero),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDesignTokens.space5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: AppDesignTokens.space8,
                        height: AppDesignTokens.space1,
                        decoration: BoxDecoration(
                          color: colors.onSurfaceVariant.withValues(alpha: .35),
                          borderRadius:
                              BorderRadius.circular(AppDesignTokens.radiusPill),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDesignTokens.space4),
                    Text(AppStrings.goalAddContributionTitle,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppDesignTokens.space1),
                    Text(widget.progress.goal.name,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: AppDesignTokens.space3),
                    TextField(
                      key: const ValueKey('goal-contribution-amount'),
                      controller: _amountController,
                      autofocus: true,
                      enabled: !_saving,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: AppStrings.quickAddAmountLabel,
                        hintText: AppStrings.quickAddAmountHint,
                        prefixText: AppStrings.egpPrefix,
                        errorText: _amountError,
                      ),
                      onChanged: (_) => setState(() => _amountError = null),
                    ),
                    if (suggested != null && suggested > 0) ...[
                      const SizedBox(height: AppDesignTokens.space2),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          label: Text(AppStrings.goalSuggestedAmount(
                            CurrencyFormatters.formatMinorUnits(suggested),
                          )),
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                    _amountController.text = (suggested ~/ 100)
                                            .toString() +
                                        (suggested % 100 == 0
                                            ? ''
                                            : '.${(suggested % 100).toString().padLeft(2, '0')}');
                                    _amountError = null;
                                  }),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppDesignTokens.space3),
                    TextField(
                      key: const ValueKey('goal-contribution-note'),
                      controller: _noteController,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: AppStrings.quickAddNote,
                      ),
                    ),
                    const SizedBox(height: AppDesignTokens.space2),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                size: AppDesignTokens.iconSmall),
                            const SizedBox(width: AppDesignTokens.space2),
                            Expanded(
                              child: Text(AppStrings.goalContributionDate(
                                DateFormat.yMMMd().format(_date),
                              )),
                            ),
                          ],
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: _saving ? null : _pickDate,
                            style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48)),
                            child: const Text(AppStrings.goalChangeDate),
                          ),
                        ),
                      ],
                    ),
                    if (_saveError != null) ...[
                      const SizedBox(height: AppDesignTokens.space2),
                      Text(_saveError!, style: TextStyle(color: colors.error)),
                    ],
                    const SizedBox(height: AppDesignTokens.space3),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(_saving
                          ? AppStrings.goalSaving
                          : AppStrings.goalSaveContribution),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
