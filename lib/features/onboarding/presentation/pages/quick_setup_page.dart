import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_units.dart';
import '../../../backup/data/services/file_handler.dart';
import '../../../backup/presentation/dialogs/backup_dialog.dart';
import '../../../budget_plan/domain/services/budget_plan_calculator.dart';
import '../../../budget_plan/domain/services/budget_plan_validator.dart';
import '../providers/quick_setup_providers.dart';
import '../quick_setup_strings.dart';

class QuickSetupPage extends ConsumerStatefulWidget {
  const QuickSetupPage({
    super.key,
    required this.settings,
    this.replaceExisting = false,
  });

  final Map<String, dynamic> settings;
  final bool replaceExisting;

  @override
  ConsumerState<QuickSetupPage> createState() => _QuickSetupPageState();
}

class _QuickSetupPageState extends ConsumerState<QuickSetupPage> {
  final _incomeController = TextEditingController();
  int _step = 0;
  String _planName = QuickSetupStrings.template503020;
  List<_SetupBucket> _buckets = [];
  String? _error;
  bool _saving = false;

  static const _stepNames = [
    'welcome',
    'currency',
    'income',
    'choosePlan',
    'customize',
    'review',
    'finish',
  ];

  @override
  void initState() {
    super.initState();
    final draft = widget.settings['draft'];
    if (draft is Map) {
      final map = Map<String, dynamic>.from(draft);
      final candidate = map['step'];
      _step =
          candidate is int && candidate >= 0 && candidate <= 6 ? candidate : 0;
      _planName = map['planName'] as String? ?? _planName;
      _incomeController.text = map['income'] as String? ?? '';
      final rawBuckets = map['buckets'];
      if (rawBuckets is List) {
        _buckets = rawBuckets
            .map((item) => _SetupBucket.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();
      }
    }
    if (_buckets.isEmpty) _selectTemplate(QuickSetupStrings.template503020);
  }

  @override
  void dispose() {
    _incomeController.dispose();
    super.dispose();
  }

  void _selectTemplate(String name) {
    final specs = name == QuickSetupStrings.templateFive
        ? [
            (QuickSetupStrings.needs, 50, 'spending'),
            (QuickSetupStrings.wants, 15, 'spending'),
            (QuickSetupStrings.savings, 15, 'saving'),
            (QuickSetupStrings.investments, 15, 'saving'),
            (QuickSetupStrings.giving, 5, 'spending'),
          ]
        : [
            ('Needs', 50, 'spending'),
            (QuickSetupStrings.wants, 30, 'spending'),
            (QuickSetupStrings.savings, 20, 'saving'),
          ];
    setState(() {
      _planName = name;
      _buckets = specs
          .map((item) => _SetupBucket(
                id: item.$1.toLowerCase(),
                name: item.$1,
                percentage: item.$2,
                type: item.$3,
                categories: [_SetupCategory(name: item.$1)],
              ))
          .toList();
      _error = null;
    });
  }

  Map<String, dynamic> _draftJson(int step) => {
        'step': step,
        'stepName': _stepNames[step],
        'planName': _planName,
        'income': _incomeController.text,
        'buckets': _buckets.map((bucket) => bucket.toJson()).toList(),
      };

  Future<void> _saveDraft(int nextStep) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(quickSetupControllerProvider)
          .saveDraft(_draftJson(nextStep));
      if (mounted) {
        setState(() {
          _step = nextStep;
          _saving = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = QuickSetupStrings.couldNotSaveStep;
        });
      }
    }
  }

  int get _incomeMinor => MoneyUnits.parseEgp(_incomeController.text);

  List<int> _bucketAmounts() => BudgetPlanCalculator.allocateBuckets(
        _incomeMinor,
        _buckets.map((bucket) => bucket.percentage).toList(),
      );

  void _prepareReview() {
    final amounts = _bucketAmounts();
    for (var i = 0; i < _buckets.length; i++) {
      final split = BudgetPlanCalculator.splitBucketEqually(
        amounts[i],
        _buckets[i].categories.length,
      );
      for (var j = 0; j < split.length; j++) {
        _buckets[i].categories[j].amountMinor = split[j];
      }
    }
  }

  bool _validateCustomize() {
    if (_buckets.isEmpty ||
        _buckets.any((bucket) =>
            bucket.name.trim().isEmpty ||
            bucket.categories.isEmpty ||
            bucket.categories
                .any((category) => category.name.trim().isEmpty))) {
      _error = QuickSetupStrings.invalidCustomize;
      return false;
    }
    if (_buckets.fold<int>(0, (sum, bucket) => sum + bucket.percentage) !=
            100 ||
        _buckets.any(
            (bucket) => bucket.percentage < 1 || bucket.percentage > 100)) {
      _error = QuickSetupStrings.invalidPercentages;
      return false;
    }
    return true;
  }

  bool _validateReview() {
    final amounts = _bucketAmounts();
    for (var i = 0; i < _buckets.length; i++) {
      final total = _buckets[i].categories.fold<BigInt>(
            BigInt.zero,
            (sum, category) => sum + BigInt.from(category.amountMinor),
          );
      if (_buckets[i].categories.any((category) => category.amountMinor < 0) ||
          total != BigInt.from(amounts[i])) {
        _error =
            '${_buckets[i].name}: category amounts must total EGP ${(amounts[i] / 100).toStringAsFixed(2)}.';
        return false;
      }
    }
    return true;
  }

  Future<void> _continue() async {
    try {
      switch (_step) {
        case 0:
        case 1:
          await _saveDraft(_step + 1);
          return;
        case 2:
          if (_incomeMinor <= 0) {
            setState(() => _error = QuickSetupStrings.invalidIncome);
            return;
          }
          await _saveDraft(3);
          return;
        case 3:
          await _saveDraft(4);
          return;
        case 4:
          if (!_validateCustomize()) {
            setState(() {});
            return;
          }
          _prepareReview();
          await _saveDraft(5);
          return;
        case 5:
          if (!_validateReview()) {
            setState(() {});
            return;
          }
          await _saveDraft(6);
          return;
        case 6:
          await _finish();
          return;
      }
    } on FormatException {
      setState(() => _error = QuickSetupStrings.invalidMoney);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
    }
  }

  Future<void> _finish() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(quickSetupControllerProvider).completeSetup(
            incomeMinor: _incomeMinor,
            planName: _planName,
            buckets: _buckets.map((bucket) => bucket.toJson()).toList(),
            replaceExisting: widget.replaceExisting,
          );
      if (mounted) {
        setState(() => _saving = false);
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = QuickSetupStrings.saveFailed;
        });
      }
    }
  }

  Future<void> _back() async {
    if (_step == 0) return;
    await _saveDraft(_step - 1);
  }

  Future<void> _importPlan() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final source = await FileHandler.pickJsonFile();
      if (source == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      final plan = BudgetPlanValidator.parse(source);
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('${QuickSetupStrings.importTitle} ${plan['name']}?'),
          content: SizedBox(
            width: 420,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: SingleChildScrollView(
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                children: (plan['buckets'] as List).map((item) {
                  final bucket = Map<String, dynamic>.from(item as Map);
                  return ListTile(
                    title: Text(bucket['name'] as String),
                    trailing: Text('${bucket['percent']}%'),
                  );
                }).toList(),
              )),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text(QuickSetupStrings.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text(QuickSetupStrings.applyPlan)),
          ],
        ),
      );
      if (accepted == true) {
        setState(() {
          _planName = plan['name'] as String;
          _buckets = (plan['buckets'] as List).map((item) {
            final bucket = Map<String, dynamic>.from(item as Map);
            final names =
                (bucket['suggestedCategoryNames'] as List? ?? [bucket['name']])
                    .cast<String>();
            return _SetupBucket(
              id: bucket['id'] as String,
              name: bucket['name'] as String,
              percentage: bucket['percent'] as int,
              type: bucket['type'] as String? ??
                  (bucket['name'].toString().toLowerCase().contains('saving') ||
                          bucket['name']
                              .toString()
                              .toLowerCase()
                              .contains('investment')
                      ? 'saving'
                      : 'spending'),
              categories:
                  names.map((name) => _SetupCategory(name: name)).toList(),
            );
          }).toList();
        });
      }
      if (mounted) setState(() => _saving = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '${QuickSetupStrings.importInvalid} $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_step + 1) / _stepNames.length;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark ? AppColors.darkGradient : AppColors.lightGradient,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.violet,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.auto_graph_rounded,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        const Text(QuickSetupStrings.brand,
                            style: TextStyle(
                                fontSize: 24, fontWeight: FontWeight.w800)),
                        const Spacer(),
                        Text('${_step + 1} / 7',
                            style: Theme.of(context).textTheme.labelLarge),
                      ],
                    ),
                    const SizedBox(height: 22),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                          value: progress, minHeight: 7),
                    ),
                    const SizedBox(height: 22),
                    Card(
                      elevation: 0,
                      color: Theme.of(context)
                          .colorScheme
                          .surface
                          .withValues(alpha: .82),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                            color: Theme.of(context)
                                .colorScheme
                                .outline
                                .withValues(alpha: .14)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _buildStep(context),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                          liveRegion: true,
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: AppColors.coral,
                                  fontWeight: FontWeight.w600))),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        if (_step > 0)
                          OutlinedButton(
                            onPressed: _saving ? null : _back,
                            child: const Text(QuickSetupStrings.back),
                          ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _saving ? null : _continue,
                          child: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : Text(_step == 6
                                  ? QuickSetupStrings.finishSetup
                                  : QuickSetupStrings.continueLabel),
                        ),
                      ],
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

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.account_balance_wallet_rounded,
                size: 42, color: AppColors.violet),
            const SizedBox(height: 16),
            const Text(QuickSetupStrings.welcomeTitle,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            const Text(QuickSetupStrings.welcomeBody),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () async {
                      await BackupDialog.show(context);
                      ref.invalidate(quickSetupStateProvider);
                    },
              icon: const Icon(Icons.restore_rounded),
              label: const Text(QuickSetupStrings.restoreBackup),
            ),
          ],
        );
      case 1:
        return const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(QuickSetupStrings.currencyTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            SizedBox(height: 12),
            ListTile(
                leading: Icon(Icons.currency_exchange),
                title: Text(QuickSetupStrings.egyptianPound),
                subtitle: Text(QuickSetupStrings.currencyCode),
                trailing: Icon(Icons.check_circle, color: AppColors.mint)),
            Text(QuickSetupStrings.currencyBody),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(QuickSetupStrings.incomeTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(QuickSetupStrings.incomeQuestion),
            const SizedBox(height: 18),
            TextField(
              controller: _incomeController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: QuickSetupStrings.incomeTitle,
                  prefixText: 'EGP ',
                  border: OutlineInputBorder()),
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(QuickSetupStrings.choosePlanTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            _planOption(QuickSetupStrings.template503020,
                QuickSetupStrings.template503020Description),
            const SizedBox(height: 8),
            _planOption(QuickSetupStrings.templateFive,
                QuickSetupStrings.templateFiveDescription),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _planName = QuickSetupStrings.customPlanName;
                _buckets = [
                  _SetupBucket(
                      id: 'needs',
                      name: 'Needs',
                      percentage: 50,
                      type: 'spending',
                      categories: [_SetupCategory(name: 'Needs')]),
                  _SetupBucket(
                      id: 'wants',
                      name: 'Wants',
                      percentage: 30,
                      type: 'spending',
                      categories: [_SetupCategory(name: 'Wants')]),
                  _SetupBucket(
                      id: 'savings',
                      name: 'Savings',
                      percentage: 20,
                      type: 'saving',
                      categories: [_SetupCategory(name: 'Savings')]),
                ];
              }),
              icon: const Icon(Icons.tune_rounded),
              label: const Text(QuickSetupStrings.customPlan),
            ),
            TextButton.icon(
                onPressed: _importPlan,
                icon: const Icon(Icons.file_upload_outlined),
                label: const Text(QuickSetupStrings.importPlan)),
            Text('${QuickSetupStrings.selectedPlan}: $_planName',
                style: Theme.of(context).textTheme.labelLarge),
          ],
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(QuickSetupStrings.customizeTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
                '${QuickSetupStrings.adjustBuckets} ${_buckets.fold<int>(0, (sum, bucket) => sum + bucket.percentage)}%'),
            const SizedBox(height: 12),
            ..._buckets.asMap().entries.map((entry) {
              final index = entry.key;
              final bucket = entry.value;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: TextFormField(
                                  initialValue: bucket.name,
                                  maxLength: 40,
                                  decoration: const InputDecoration(
                                      labelText: QuickSetupStrings.bucketName),
                                  onChanged: (value) => bucket.name = value)),
                          const SizedBox(width: 10),
                          SizedBox(
                              width: 82,
                              child: TextFormField(
                                  initialValue: bucket.percentage.toString(),
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText:
                                          QuickSetupStrings.percentLabel),
                                  onChanged: (value) => setState(() => bucket
                                      .percentage = int.tryParse(value) ?? 0))),
                          IconButton(
                              tooltip: QuickSetupStrings.removeBucket,
                              onPressed: _buckets.length <= 1
                                  ? null
                                  : () =>
                                      setState(() => _buckets.removeAt(index)),
                              icon: const Icon(Icons.delete_outline)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...bucket.categories.asMap().entries.map((categoryEntry) {
                        final categoryIndex = categoryEntry.key;
                        final category = categoryEntry.value;
                        return Row(children: [
                          Expanded(
                              child: TextFormField(
                                  initialValue: category.name,
                                  maxLength: 40,
                                  decoration: const InputDecoration(
                                      labelText: QuickSetupStrings.category),
                                  onChanged: (value) => category.name = value)),
                          IconButton(
                              tooltip: QuickSetupStrings.removeCategory,
                              onPressed: bucket.categories.length <= 1
                                  ? null
                                  : () => setState(() => bucket.categories
                                      .removeAt(categoryIndex)),
                              icon: const Icon(Icons.remove_circle_outline)),
                        ]);
                      }),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                              onPressed: _buckets.fold<int>(
                                          0,
                                          (sum, item) =>
                                              sum + item.categories.length) >=
                                      30
                                  ? null
                                  : () => setState(() => bucket.categories.add(
                                      _SetupCategory(
                                          name:
                                              QuickSetupStrings.newCategory))),
                              icon: const Icon(Icons.add),
                              label:
                                  const Text(QuickSetupStrings.addCategory))),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(QuickSetupStrings.savingBucket),
                        value: bucket.type == 'saving',
                        onChanged: (value) => setState(
                            () => bucket.type = value ? 'saving' : 'spending'),
                      ),
                    ],
                  ),
                ),
              );
            }),
            OutlinedButton.icon(
              onPressed: _buckets.length >= 12
                  ? null
                  : () => setState(() => _buckets.add(_SetupBucket(
                        id: 'bucket_${DateTime.now().microsecondsSinceEpoch}',
                        name: QuickSetupStrings.newBucket,
                        percentage: 1,
                        type: 'spending',
                        categories: [_SetupCategory(name: 'New category')],
                      ))),
              icon: const Icon(Icons.add),
              label: const Text(QuickSetupStrings.addBucket),
            ),
          ],
        );
      case 5:
        final amounts = _bucketAmounts();
        final totalAllocated =
            _buckets.expand((bucket) => bucket.categories).fold<BigInt>(
                  BigInt.zero,
                  (sum, category) => sum + BigInt.from(category.amountMinor),
                );
        final remaining = BigInt.from(_incomeMinor) - totalAllocated;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(QuickSetupStrings.reviewTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
                '${QuickSetupStrings.reviewIncome}: EGP ${(_incomeMinor / 100).toStringAsFixed(2)}'),
            const SizedBox(height: 12),
            ..._buckets.asMap().entries.map((entry) {
              final i = entry.key;
              final bucket = entry.value;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${bucket.name} · ${bucket.percentage}%  —  EGP ${(amounts[i] / 100).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      ...bucket.categories.map((category) => TextFormField(
                            key: ValueKey('${bucket.id}_${category.name}'),
                            initialValue:
                                (category.amountMinor / 100).toStringAsFixed(2),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                                labelText:
                                    '${category.name} ${QuickSetupStrings.categoryLimit}'),
                            onChanged: (value) {
                              try {
                                category.amountMinor =
                                    MoneyUnits.parseEgp(value);
                              } catch (_) {
                                category.amountMinor = -1;
                              }
                              setState(() {});
                            },
                          )),
                      Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                              '${QuickSetupStrings.categoryTotal}: EGP ${(bucket.categories.fold<BigInt>(BigInt.zero, (sum, c) => sum + BigInt.from(c.amountMinor)).toDouble() / 100).toStringAsFixed(2)}')),
                    ],
                  ),
                ),
              );
            }),
            const Divider(height: 24),
            Text(
              '${QuickSetupStrings.totalAllocated}: EGP ${(totalAllocated.toDouble() / 100).toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              '${QuickSetupStrings.remaining}: EGP ${(remaining.toDouble() / 100).toStringAsFixed(2)}',
              style: TextStyle(
                color:
                    remaining == BigInt.zero ? AppColors.mint : AppColors.coral,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(QuickSetupStrings.reviewBalance,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.mint, size: 48),
            const SizedBox(height: 12),
            const Text(QuickSetupStrings.finishTitle,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(QuickSetupStrings.finishBody),
            const SizedBox(height: 12),
            Text(
                'Monthly income: EGP ${(_incomeMinor / 100).toStringAsFixed(2)}'),
            Text('${QuickSetupStrings.finishBuckets}: ${_buckets.length}'),
          ],
        );
    }
  }

  Widget _planOption(String name, String description) => RadioListTile<String>(
        value: name,
        groupValue: _planName,
        onChanged: (value) => setState(() => _selectTemplate(value!)),
        title: Text(name),
        subtitle: Text(description),
        dense: true,
      );
}

class _SetupBucket {
  _SetupBucket({
    required this.id,
    required this.name,
    required this.percentage,
    required this.type,
    required this.categories,
  });
  final String id;
  String name;
  int percentage;
  String type;
  final List<_SetupCategory> categories;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'percentage': percentage,
        'type': type,
        'categories': categories.map((category) => category.toJson()).toList(),
      };

  factory _SetupBucket.fromJson(Map<String, dynamic> json) => _SetupBucket(
        id: json['id'] as String,
        name: json['name'] as String,
        percentage: json['percentage'] as int? ?? json['percent'] as int? ?? 1,
        type: json['type'] as String? ?? 'spending',
        categories: (json['categories'] as List? ??
                [
                  {'name': json['name'], 'amountMinor': 0}
                ])
            .map((item) =>
                _SetupCategory.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

class _SetupCategory {
  _SetupCategory({this.id, required this.name, this.amountMinor = 0});
  String? id;
  String name;
  int amountMinor;

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'name': name,
        'amountMinor': amountMinor,
      };
  factory _SetupCategory.fromJson(Map<String, dynamic> json) => _SetupCategory(
        id: json['id'] as String?,
        name: json['name'] as String,
        amountMinor: json['amountMinor'] as int? ?? 0,
      );
}
