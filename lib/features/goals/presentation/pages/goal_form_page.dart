import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_design_tokens.dart';
import '../../../onboarding/presentation/dialogs/budget_plan_management_dialog.dart';
import '../../domain/entities/goal.dart';
import '../providers/goal_providers.dart';
import '../../../transactions/domain/services/quick_add_amount_parser.dart';

class GoalFormPage extends ConsumerStatefulWidget {
  const GoalFormPage({super.key, this.goal});

  final Goal? goal;

  @override
  ConsumerState<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends ConsumerState<GoalFormPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  DateTime? _targetDate;
  String? _selectedCategoryId;
  String? _nameError;
  String? _amountError;
  String? _saveError;
  bool _saving = false;

  bool get _isEditing => widget.goal != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.goal?.name ?? '');
    _amountController = TextEditingController(
      text: widget.goal == null
          ? ''
          : (widget.goal!.targetPiastres ~/ 100).toString() +
              (widget.goal!.targetPiastres % 100 == 0
                  ? ''
                  : '.${(widget.goal!.targetPiastres % 100).toString().padLeft(2, '0')}'),
    );
    _targetDate = widget.goal?.targetDate;
    _selectedCategoryId = widget.goal?.categoryId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String? _validateName() {
    final value = _nameController.text.trim();
    if (value.isEmpty) return AppStrings.goalNameRequired;
    if (value.length > 40) return AppStrings.goalNameTooLong;
    return null;
  }

  String? _validateAmount() {
    if (_amountController.text.trim().isEmpty) {
      return AppStrings.goalAmountRequired;
    }
    try {
      QuickAddAmountParser.parse(_amountController.text);
      return null;
    } on FormatException catch (error) {
      if (error.message.contains('EGP 1,000,000')) {
        return AppStrings.goalAmountTooLarge;
      }
      return AppStrings.goalAmountInvalid;
    }
  }

  Future<void> _save(List categories) async {
    if (_saving) return;
    final nameError = _validateName();
    final amountError = _validateAmount();
    final now = dateOnly(ref.read(goalClockProvider)());
    final dateError = _targetDate != null &&
            ((_isEditing &&
                    dateOnly(_targetDate!)
                        .isBefore(dateOnly(widget.goal!.createdAt))) ||
                (!_isEditing && dateOnly(_targetDate!).isBefore(now)))
        ? (_isEditing
            ? AppStrings.goalDateBeforeCreation
            : AppStrings.goalDateMustBeTodayOrLater)
        : null;
    if (nameError != null || amountError != null || dateError != null) {
      setState(() {
        _nameError = nameError;
        _amountError = amountError;
        _saveError = dateError;
      });
      return;
    }
    if (categories.isEmpty) return;

    final amount = QuickAddAmountParser.parse(_amountController.text);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final repository = ref.read(goalRepositoryProvider);
      if (_isEditing) {
        await repository.updateGoal(
          widget.goal!.copyWith(
            name: _nameController.text.trim(),
            targetPiastres: amount,
            targetDate: _targetDate,
            clearTargetDate: _targetDate == null,
            categoryId: _selectedCategoryId ?? categories.first.id,
          ),
        );
      } else {
        await repository.createGoal(
          id: now.microsecondsSinceEpoch.toString(),
          name: _nameController.text.trim(),
          targetPiastres: amount,
          createdAt: now,
          targetDate: _targetDate,
          categoryId: _selectedCategoryId ?? categories.first.id,
        );
      }
      ref.invalidate(allGoalProgressProvider);
      ref.invalidate(savingGoalCategoriesProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = AppStrings.goalSaveFailed;
        });
      }
    }
  }

  Future<void> _pickDate() async {
    final today = dateOnly(ref.read(goalClockProvider)());
    final selected = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? today,
      firstDate: _isEditing ? DateTime(2000) : today,
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() {
        _targetDate = dateOnly(selected);
        _saveError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(savingGoalCategoriesProvider);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
            _isEditing ? AppStrings.goalEditTitle : AppStrings.goalCreateTitle),
      ),
      body: SafeArea(
        child: categoriesAsync.when(
          skipLoadingOnReload: true,
          skipLoadingOnRefresh: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: Text(AppStrings.goalLoadCategoriesFailed)),
          data: (available) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppDesignTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (available.isEmpty) ...[
                  Icon(Icons.savings_outlined,
                      size: AppDesignTokens.space10,
                      color: colors.onSurfaceVariant),
                  const SizedBox(height: AppDesignTokens.space3),
                  Text(AppStrings.goalNoSavingCategoryTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center),
                  const SizedBox(height: AppDesignTokens.space2),
                  Text(AppStrings.goalNoSavingCategoryDescription,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: AppDesignTokens.space4),
                  FilledButton.icon(
                    onPressed: () =>
                        BudgetPlanManagementDialog.show(context, ref),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text(AppStrings.goalOpenBudgetPlan),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                  ),
                  const SizedBox(height: AppDesignTokens.space2),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    child: const Text(AppStrings.csvCancel),
                  ),
                ] else ...[
                  TextField(
                    key: const ValueKey('goal-name'),
                    controller: _nameController,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: AppStrings.goalNameLabel,
                      errorText: _nameError,
                    ),
                    onChanged: (_) => setState(() => _nameError = null),
                  ),
                  const SizedBox(height: AppDesignTokens.space3),
                  TextField(
                    key: const ValueKey('goal-target-amount'),
                    controller: _amountController,
                    enabled: !_saving,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: AppStrings.goalTargetAmountLabel,
                      hintText: AppStrings.quickAddAmountHint,
                      prefixText: AppStrings.egpPrefix,
                      helperText: AppStrings.goalAmountHelper,
                      errorText: _amountError,
                    ),
                    onChanged: (_) => setState(() => _amountError = null),
                  ),
                  const SizedBox(height: AppDesignTokens.space3),
                  InputDecorator(
                    decoration: const InputDecoration(
                        labelText: AppStrings.goalTargetDateLabel),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_targetDate == null
                            ? AppStrings.goalNoTargetDate
                            : MaterialLocalizations.of(context)
                                .formatMediumDate(_targetDate!)),
                        const SizedBox(height: AppDesignTokens.space1),
                        Wrap(
                          spacing: AppDesignTokens.space1,
                          runSpacing: AppDesignTokens.space1,
                          children: [
                            TextButton(
                              onPressed: _saving ? null : _pickDate,
                              style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48)),
                              child: Text(_targetDate == null
                                  ? AppStrings.goalChooseDate
                                  : AppStrings.goalChangeDate),
                            ),
                            if (_targetDate != null)
                              IconButton(
                                tooltip: AppStrings.goalClearDate,
                                onPressed: _saving
                                    ? null
                                    : () => setState(() => _targetDate = null),
                                icon: const Icon(Icons.close),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (available.length > 1) ...[
                    const SizedBox(height: AppDesignTokens.space3),
                    DropdownButtonFormField<String>(
                      value: available.any((c) => c.id == _selectedCategoryId)
                          ? _selectedCategoryId
                          : available.first.id,
                      decoration: const InputDecoration(
                          labelText: AppStrings.goalContributionCategory),
                      items: [
                        for (final category in available)
                          DropdownMenuItem(
                              value: category.id, child: Text(category.name)),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) =>
                              setState(() => _selectedCategoryId = value),
                    ),
                  ] else
                    Padding(
                      padding:
                          const EdgeInsets.only(top: AppDesignTokens.space3),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          AppStrings.goalContributionCategoryValue(
                              available.first.name),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                    ),
                  if (_saveError != null) ...[
                    const SizedBox(height: AppDesignTokens.space2),
                    Text(_saveError!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: AppDesignTokens.space5),
                  FilledButton(
                    onPressed: _saving ? null : () => _save(available),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    child: Text(
                        _saving ? AppStrings.goalSaving : AppStrings.goalSave),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
