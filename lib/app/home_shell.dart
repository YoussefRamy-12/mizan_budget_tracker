import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_design_tokens.dart';
import '../core/strings/app_strings.dart';
import '../core/widgets/glass_card.dart';
import '../core/widgets/orb_background.dart';
import '../features/about/presentation/pages/about_screen.dart';
import '../features/analytics/presentation/pages/analysis_page.dart';
import '../features/backup/presentation/dialogs/backup_dialog.dart';
import '../features/budgets/presentation/pages/budgets_page.dart';
import '../features/categories/presentation/providers/category_providers.dart';
import '../features/dashboard/presentation/pages/dashboard_page.dart';
import '../features/onboarding/presentation/dialogs/budget_plan_management_dialog.dart';
import '../features/budget_plan/data/services/budget_plan_file_service.dart';
import '../features/shared/presentation/providers/storage_providers.dart';
import '../features/onboarding/presentation/quick_setup_strings.dart';
import '../features/transactions/presentation/dialogs/add_transaction_dialog.dart';
import '../features/transactions/presentation/pages/transactions_page.dart';
import '../features/transactions/presentation/providers/transaction_providers.dart';
import 'theme_provider.dart';

final currentTabProvider = StateProvider<int>((ref) => 0);

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final currentTab = ref.watch(currentTabProvider);
    final wide = MediaQuery.of(context).size.width >= 900;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final categoriesAsync = ref.watch(categoryListNotifierProvider);
    final transactionsAsync = ref.watch(transactionListNotifierProvider);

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

    final pages = [
      DashboardPage(
        dark: dark,
        transactionCount: transactionsAsync.valueOrNull?.length ?? 0,
        onOpenBackup: () => BackupDialog.show(context),
        onNavigateToActivity: () {
          ref.read(currentTabProvider.notifier).state = 1;
        },
      ),
      TransactionsPage(dark: dark),
      BudgetsPage(dark: dark),
      AnalysisPage(dark: dark),
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    dark
                        ? AppDesignTokens.darkBackground
                        : AppDesignTokens.lightBackground,
                    dark
                        ? AppDesignTokens.darkSurface
                        : AppDesignTokens.lightSurface
                  ],
                ),
              ),
            ),
          ),
          const Positioned(
            top: -80,
            right: -60,
            child: GlowingOrb(color: AppDesignTokens.accentFill, size: 220),
          ),
          const Positioned(
            bottom: 80,
            left: -100,
            child: GlowingOrb(color: AppDesignTokens.darkAccentText, size: 230),
          ),
          SafeArea(
            child: Row(
              children: [
                if (wide) _buildSideNav(context, ref, dark, currentTab),
                Expanded(
                  child: Column(
                    children: [
                      _buildTopBar(context, ref, dark, wide, currentTab),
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
                              child: pages[currentTab],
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
      floatingActionButton: wide
          ? FloatingActionButton.extended(
              onPressed: () => AddTransactionDialog.show(context),
              icon: const Icon(Icons.add),
              label: const Text('Add transaction'),
              backgroundColor: AppDesignTokens.accentFill,
              foregroundColor: AppDesignTokens.accentForeground,
            )
          : null,
      bottomNavigationBar: wide
          ? null
          : NavigationBarTheme(
              data: NavigationBarThemeData(
                height: textScale >= 1.5 ? 116 : 88,
                indicatorColor:
                    Theme.of(context).colorScheme.surface.withValues(alpha: 0),
                labelTextStyle: MaterialStateProperty.all(
                  TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: textScale >= 1.5 ? 9 : 12,
                    fontWeight: FontWeight.w600,
                    height: 1,
                  ),
                ),
                iconTheme: MaterialStateProperty.resolveWith<IconThemeData?>(
                  (states) {
                    final selected = states.contains(MaterialState.selected);
                    return IconThemeData(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    );
                  },
                ),
              ),
              child: NavigationBar(
                height: textScale >= 1.5 ? 116 : 88,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                selectedIndex: currentTab > 1 ? currentTab + 1 : currentTab,
                onDestinationSelected: (v) {
                  if (v == 2) {
                    AddTransactionDialog.show(context);
                  } else {
                    ref.read(currentTabProvider.notifier).state =
                        v > 2 ? v - 1 : v;
                  }
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.grid_view_rounded),
                    label: AppStrings.navigationHome,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long_rounded),
                    label: AppStrings.navigationActivity,
                  ),
                  NavigationDestination(
                    icon: SizedBox(
                      width: 48,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppDesignTokens.accentFill,
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 30,
                          color: AppDesignTokens.accentForeground,
                        ),
                      ),
                    ),
                    selectedIcon: SizedBox(
                      width: 48,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppDesignTokens.accentFill,
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 32,
                          color: AppDesignTokens.accentForeground,
                        ),
                      ),
                    ),
                    label: AppStrings.navigationAdd,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    label: AppStrings.navigationBudgets,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.insights_rounded),
                    label: AppStrings.navigationAnalysis,
                  ),
                ],
              ),
            ),
    );
  }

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
            colors: [
              dark
                  ? AppDesignTokens.darkBackground
                  : AppDesignTokens.lightBackground,
              dark ? AppDesignTokens.darkSurface : AppDesignTokens.lightSurface
            ],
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
                        color: Theme.of(context)
                            .colorScheme
                            .errorContainer
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        color: Theme.of(context).colorScheme.error,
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
                          backgroundColor: AppDesignTokens.accentFill,
                          foregroundColor: AppDesignTokens.accentForeground,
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
    bool dark,
    bool wide,
    int currentTab,
  ) {
    final month = ref.watch(selectedMonthProvider);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        wide ? 28 : 18,
        wide ? 22 : 12,
        wide ? 28 : 18,
        10,
      ),
      child: Row(
        children: [
          if (!wide) ...[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppDesignTokens.accentFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_graph_rounded,
                  color: AppDesignTokens.accentForeground),
            ),
            const SizedBox(width: 6),
            const Text(
              'mizan',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
          if (wide) ...[
            Text(
              [
                'Overview',
                'Transactions',
                'Budgets',
                'Budget Analysis'
              ][currentTab],
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
          ] else
            const Spacer(),
          IconButton(
            tooltip: 'Previous month',
            onPressed: () {
              ref.read(selectedMonthProvider.notifier).state =
                  DateTime(month.year, month.month - 1);
            },
            icon: const Icon(Icons.chevron_left),
          ),
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              DateFormat('MMM yy').format(month),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            onPressed: () {
              ref.read(selectedMonthProvider.notifier).state =
                  DateTime(month.year, month.month + 1);
            },
            icon: const Icon(Icons.chevron_right),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Profile and menu',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            onPressed: () => _showProfileMenu(context, ref, dark),
            icon: Icon(
              dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  void _showProfileMenu(BuildContext context, WidgetRef ref, bool dark) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        void closeThen(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Your Mizan',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  button: true,
                  label: 'Backup & Restore',
                  onTap: () => closeThen(() => BackupDialog.show(context)),
                  child: ExcludeSemantics(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: ListTile(
                        leading: const Icon(Icons.backup_outlined),
                        title: const Text('Backup & Restore'),
                        onTap: () =>
                            closeThen(() => BackupDialog.show(context)),
                      ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text(QuickSetupStrings.menuBudgetPlan),
                  onTap: () => closeThen(
                      () => BudgetPlanManagementDialog.show(context, ref)),
                ),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: const Text(QuickSetupStrings.exportBudgetPlan),
                  onTap: () => closeThen(() async {
                    try {
                      await BudgetPlanFileService(
                        ref.read(budgetStorageDataSourceProvider),
                      ).downloadCurrentPlan();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text(QuickSetupStrings.backupExportStarted),
                          ),
                        );
                      }
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                '${QuickSetupStrings.exportFailed} $error'),
                          ),
                        );
                      }
                    }
                  }),
                ),
                const Divider(),
                const ListTile(
                  title: Text('Appearance'),
                  dense: true,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in const [
                      ('system', 'System', Icons.settings_suggest_outlined),
                      ('light', 'Light', Icons.light_mode_outlined),
                      ('dark', 'Dark', Icons.dark_mode_outlined),
                    ])
                      Builder(
                        builder: (context) {
                          final selected = option.$1 == 'dark' && dark;
                          final scheme = Theme.of(context).colorScheme;
                          return Material(
                            color: selected
                                ? scheme.secondaryContainer
                                : scheme.surfaceContainerHighest,
                            shape: const StadiumBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: ChoiceChip(
                              label: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: selected
                                      ? scheme.secondaryContainer
                                      : scheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(
                                    AppDesignTokens.radiusPill,
                                  ),
                                ),
                                child: Text(option.$2),
                              ),
                              avatar: Icon(option.$3, size: 18),
                              selected: selected,
                              selectedColor: AppDesignTokens.transparent,
                              backgroundColor: AppDesignTokens.transparent,
                              labelStyle: TextStyle(
                                color: selected
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                              side: BorderSide(
                                color: scheme.outline.withValues(alpha: .4),
                              ),
                              shape: const StadiumBorder(),
                              onSelected: (_) => closeThen(() {
                                final mode = switch (option.$1) {
                                  'light' => ThemeMode.light,
                                  'dark' => ThemeMode.dark,
                                  _ => ThemeMode.system,
                                };
                                ref.read(themeModeProvider.notifier).state =
                                    mode;
                              }),
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About Mizan'),
                  onTap: () => closeThen(() => AboutScreen.show(context)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSideNav(
    BuildContext context,
    WidgetRef ref,
    bool dark,
    int currentTab,
  ) {
    const tabs = ['Overview', 'Transactions', 'Budgets', 'Analysis'];
    const icons = [
      Icons.grid_view_rounded,
      Icons.receipt_long_rounded,
      Icons.account_balance_wallet_outlined,
      Icons.insights_rounded,
    ];

    return Container(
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
                    colors: [
                      AppDesignTokens.accentFill,
                      AppDesignTokens.darkAccentText
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.auto_graph_rounded,
                    color: AppDesignTokens.accentForeground),
              ),
              const SizedBox(width: 11),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'mizan',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'PERSONAL FINANCE',
                    style: TextStyle(fontSize: 9, letterSpacing: 1.3),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 36),
          ...tabs.asMap().entries.map((e) {
            final isSelected = currentTab == e.key;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  ref.read(currentTabProvider.notifier).state = e.key;
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppDesignTokens.accentFill.withValues(alpha: .16)
                        : AppDesignTokens.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icons[e.key],
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : null,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        e.value,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppDesignTokens.accentFill : null,
                        ),
                      ),
                      if (isSelected) ...[
                        const Spacer(),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: AppDesignTokens.accentFill,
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
          GlassCard(
            dark: dark,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tips_and_updates_outlined,
                    color: Theme.of(context).colorScheme.primary),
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
          Icon(Icons.error_outline_rounded,
              color: Theme.of(context).colorScheme.error, size: 17),
          const SizedBox(width: 8),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
