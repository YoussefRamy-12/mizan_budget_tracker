import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/widgets/glass_card.dart';
import '../core/widgets/orb_background.dart';
import '../features/analytics/presentation/pages/analysis_page.dart';
import '../features/about/presentation/pages/about_screen.dart';
import '../features/backup/presentation/dialogs/backup_dialog.dart';
import '../features/budgets/presentation/pages/budgets_page.dart';
import '../features/categories/presentation/providers/category_providers.dart';
import '../features/dashboard/presentation/pages/dashboard_page.dart';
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

    final categoriesAsync = ref.watch(categoryListNotifierProvider);
    final transactionsAsync = ref.watch(transactionListNotifierProvider);

    if (categoriesAsync.isLoading || transactionsAsync.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final pages = [
      DashboardPage(
        dark: dark,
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AddTransactionDialog.show(context),
        icon: const Icon(Icons.add),
        label: const Text('Add transaction'),
        backgroundColor: AppColors.violet,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: currentTab,
              onDestinationSelected: (v) {
                ref.read(currentTabProvider.notifier).state = v;
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_rounded),
                  label: 'Activity',
                ),
                NavigationDestination(
                  icon: Icon(Icons.account_balance_wallet_outlined),
                  label: 'Budgets',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_rounded),
                  label: 'Analysis',
                ),
              ],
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
            const Spacer(),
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
          ],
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
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Backup & Restore',
            onPressed: () => BackupDialog.show(context),
            icon: const Icon(Icons.backup_outlined),
          ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            tooltip: 'Appearance and information',
            icon: Icon(
                dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            onSelected: (value) {
              if (value == 'about') {
                AboutScreen.show(context);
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
              PopupMenuItem(
                value: 'system',
                child: Text('System theme'),
              ),
              PopupMenuItem(
                value: 'light',
                child: Text('Light theme'),
              ),
              PopupMenuItem(
                value: 'dark',
                child: Text('Dark theme'),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'about',
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('About Mizan'),
                  ],
                ),
              ),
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
                    colors: [AppColors.violet, AppColors.violetLight],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child:
                    const Icon(Icons.auto_graph_rounded, color: Colors.white),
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
                        icons[e.key],
                        color: isSelected ? AppColors.violet : null,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        e.value,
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
                  Text('Backup & Restore',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
