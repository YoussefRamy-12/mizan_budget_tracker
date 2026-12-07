import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/strings/app_strings.dart';
import '../core/theme/app_design_tokens.dart';
import '../core/constants/app_colors.dart';
import '../core/widgets/glass_card.dart';
import '../core/widgets/orb_background.dart';
import '../features/about/presentation/pages/about_screen.dart';
import '../features/analytics/presentation/pages/analysis_page.dart';
import '../features/backup/presentation/dialogs/backup_dialog.dart';
import '../features/budgets/presentation/pages/budgets_page.dart';
import '../features/categories/presentation/providers/category_providers.dart';
import '../features/dashboard/presentation/pages/dashboard_page.dart';
import '../features/goals/presentation/pages/goals_page.dart';
import '../features/data_protection/presentation/widgets/data_protection_banners.dart';
import '../features/onboarding/presentation/dialogs/budget_plan_management_dialog.dart';
import '../features/budget_plan/data/services/budget_plan_file_service.dart';
import '../features/shared/presentation/providers/storage_providers.dart';
import '../features/onboarding/presentation/quick_setup_strings.dart';
import '../features/transactions/presentation/dialogs/quick_add_sheet.dart';
import '../features/transactions/presentation/pages/transactions_page.dart';
import '../features/recurring/presentation/pages/recurring_page.dart';
import '../features/recurring/presentation/providers/recurring_providers.dart';
import '../features/transactions/presentation/providers/transaction_providers.dart';
import 'app_tab.dart';
import 'theme_provider.dart';

final currentTabProvider = StateProvider<AppTab>((ref) => AppTab.home);

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(recurringRulesProvider.future).then((_) {
          if (mounted) ref.invalidate(transactionListNotifierProvider);
        }).catchError((Object error, StackTrace stackTrace) {
          debugPrint('Recurring startup catch-up failed: $error');
        }),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(recurringRulesProvider.notifier).runCatchUp().catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('Recurring transaction catch-up failed: $error');
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final currentTab = ref.watch(currentTabProvider);
    final wide = MediaQuery.of(context).size.width >= 900;

    final categoriesAsync = ref.watch(categoryListNotifierProvider);
    final transactionsAsync = ref.watch(transactionListNotifierProvider);
    ref.watch(recurringRulesProvider);

    if (categoriesAsync.hasError || transactionsAsync.hasError) {
      return _buildStartupError(
        context,
        ref,
        categoriesFailed: categoriesAsync.hasError,
        transactionsFailed: transactionsAsync.hasError,
      );
    }

    if (categoriesAsync.isLoading || transactionsAsync.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final pages = <AppTab, Widget>{
      AppTab.home: DashboardPage(
        dark: dark,
        onNavigateToTab: (tab) {
          ref.read(currentTabProvider.notifier).state = tab;
        },
      ),
      AppTab.activity: TransactionsPage(dark: dark),
      AppTab.budgets: BudgetsPage(
        dark: dark,
        onOpenRecurringBills: () => _openRecurringBills(context),
      ),
      AppTab.goals: const GoalsPage(),
      AppTab.analysis: AnalysisPage(dark: dark),
    };

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors:
                      dark ? AppColors.darkGradient : AppColors.lightGradient,
                ),
              ),
            ),
          ),
          const Positioned(
            top: -80,
            right: -60,
            child: GlowingOrb(color: AppColors.orbViolet, size: 220),
          ),
          const Positioned(
            bottom: 80,
            left: -100,
            child: GlowingOrb(color: AppColors.mint, size: 230),
          ),
          SafeArea(
            child: Row(
              children: [
                if (wide) _buildSideNav(context, ref, dark, currentTab),
                Expanded(
                  child: Column(
                    children: [
                      _buildTopBar(context, ref, wide, currentTab),
                      DataProtectionBanners(
                        transactionCount:
                            transactionsAsync.valueOrNull?.length ?? 0,
                        onOpenBackup: () => BackupDialog.show(context),
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          child: SingleChildScrollView(
                            key: ValueKey(currentTab),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 28 : 18,
                              12,
                              wide ? 28 : 18,
                              110,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1200),
                              child: pages[currentTab]!,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => QuickAddSheet.show(context),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
        backgroundColor: AppColors.violet,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: wide
          ? null
          : AppTabNavigationBar(
              selectedTab: currentTab,
              onSelected: (tab) {
                ref.read(currentTabProvider.notifier).state = tab;
              },
            ),
    );
  }

  Future<void> _openRecurringBills(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text(AppStrings.recurringBillsEntry)),
            body: const SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(AppDesignTokens.space5),
                child: RecurringPage(),
              ),
            ),
          ),
        ),
      );

  Widget _buildStartupError(
    BuildContext context,
    WidgetRef ref, {
    required bool categoriesFailed,
    required bool transactionsFailed,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;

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
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: AppColors.coral.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        color: AppColors.coral,
                        size: 38,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'We couldn’t load your data',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Mizan couldn’t read some of the information saved on this device. Your existing data has not been intentionally cleared.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        height: 1.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (categoriesFailed)
                      const _StartupFailureItem(
                          label: 'Categories could not be loaded'),
                    if (transactionsFailed)
                      const _StartupFailureItem(
                          label: 'Transactions could not be loaded'),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          ref.invalidate(categoryListNotifierProvider);
                          ref.invalidate(transactionListNotifierProvider);
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.violet,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => BackupDialog.show(context),
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Try exporting a backup'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'If your saved data is still accessible, export a backup before trying again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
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

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    bool wide,
    AppTab currentTab,
  ) {
    final month = ref.watch(selectedMonthProvider);
    final monthSwitcher = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: () {
            ref.read(selectedMonthProvider.notifier).state =
                DateTime(month.year, month.month - 1);
          },
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          DateFormat('MMM yyyy').format(month),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: () {
            ref.read(selectedMonthProvider.notifier).state =
                DateTime(month.year, month.month + 1);
          },
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
    final backupButton = IconButton(
      tooltip: 'Backup & Restore',
      onPressed: () => BackupDialog.show(context),
      icon: const Icon(Icons.backup_outlined),
    );
    final profileMenu = PopupMenuButton<String>(
      tooltip: 'Profile menu',
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) async {
        if (value == 'recurring_bills') {
          await _openRecurringBills(context);
        } else if (value == 'export_plan') {
          try {
            await BudgetPlanFileService(
              ref.read(budgetStorageDataSourceProvider),
            ).downloadCurrentPlan();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text(QuickSetupStrings.backupExportStarted)),
              );
            }
          } catch (error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text('${QuickSetupStrings.exportFailed} $error')),
              );
            }
          }
        } else if (value == 'about') {
          AboutScreen.show(context);
        } else if (value == 'budget_plan') {
          BudgetPlanManagementDialog.show(context, ref);
        } else {
          final mode = switch (value) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          };
          ref.read(themeModeProvider.notifier).state = mode;
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'system', child: Text('System theme')),
        PopupMenuItem(value: 'light', child: Text('Light theme')),
        PopupMenuItem(value: 'dark', child: Text('Dark theme')),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'recurring_bills',
          child: Row(children: [
            Icon(Icons.event_repeat_outlined, size: 18),
            SizedBox(width: 10),
            Text(AppStrings.recurringBillsEntry),
          ]),
        ),
        PopupMenuItem(
          value: 'budget_plan',
          child: Row(children: [
            Icon(Icons.account_balance_wallet_outlined, size: 18),
            SizedBox(width: 10),
            Text(QuickSetupStrings.menuBudgetPlan),
          ]),
        ),
        PopupMenuItem(
          value: 'export_plan',
          child: Row(children: [
            Icon(Icons.file_download_outlined, size: 18),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                QuickSetupStrings.exportBudgetPlan,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
        PopupMenuItem(
          value: 'about',
          child: Row(children: [
            Icon(Icons.info_outline_rounded, size: 18),
            SizedBox(width: 10),
            Text('About Mizan'),
          ]),
        ),
      ],
    );
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.violet,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.auto_graph_rounded, color: Colors.white),
        ),
        const SizedBox(width: 10),
        const Text(
          'mizan',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        wide ? 28 : 18,
        wide ? 22 : 12,
        wide ? 28 : 18,
        10,
      ),
      child: wide
          ? Row(
              children: [
                Text(
                  currentTab.title,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                monthSwitcher,
                const SizedBox(width: 4),
                backupButton,
                const SizedBox(width: 4),
                profileMenu,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    brand,
                    const Spacer(),
                    profileMenu,
                  ],
                ),
                const SizedBox(height: AppDesignTokens.space2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    monthSwitcher,
                    const SizedBox(width: 4),
                    backupButton,
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildSideNav(
    BuildContext context,
    WidgetRef ref,
    bool dark,
    AppTab currentTab,
  ) {
    return Container(
      key: const ValueKey('app-tab-side-navigation'),
      width: 230,
      padding: const EdgeInsets.fromLTRB(18, 22, 14, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.violet, AppColors.violetLight],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child:
                    const Icon(Icons.auto_graph_rounded, color: Colors.white),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'mizan',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'PERSONAL FINANCE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 9, letterSpacing: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          ...AppTab.values.map((tab) {
            final isSelected = currentTab == tab;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  ref.read(currentTabProvider.notifier).state = tab;
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.violet.withValues(alpha: .16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        tab.icon,
                        color: isSelected ? AppColors.violet : null,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        tab.label,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppColors.violet : null,
                        ),
                      ),
                      if (isSelected) ...[
                        const Spacer(),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: AppColors.violet,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => BackupDialog.show(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outline
                      .withValues(alpha: 0.15),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.backup_outlined,
                      size: 18, color: AppColors.violet),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Backup & Restore',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            dark: dark,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.tips_and_updates_outlined,
                    color: AppColors.mint),
                const SizedBox(height: 8),
                const Text(
                  'Small steps add up.',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Track the little things to understand the big picture.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StartupFailureItem extends StatelessWidget {
  const _StartupFailureItem({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.coral, size: 17),
          const SizedBox(width: 8),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
