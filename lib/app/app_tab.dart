import 'package:flutter/material.dart';

import '../core/strings/app_strings.dart';

enum AppTab { home, activity, budgets, goals, analysis }

extension AppTabPresentation on AppTab {
  String get label => switch (this) {
        AppTab.home => AppStrings.navigationHome,
        AppTab.activity => AppStrings.navigationActivity,
        AppTab.budgets => AppStrings.navigationBudgets,
        AppTab.goals => AppStrings.navigationGoals,
        AppTab.analysis => AppStrings.navigationAnalysis,
      };

  String get title => switch (this) {
        AppTab.home => AppStrings.navigationHomeTitle,
        AppTab.activity => AppStrings.navigationActivityTitle,
        AppTab.budgets => AppStrings.navigationBudgetsTitle,
        AppTab.goals => AppStrings.navigationGoalsTitle,
        AppTab.analysis => AppStrings.navigationAnalysisTitle,
      };

  IconData get icon => switch (this) {
        AppTab.home => Icons.grid_view_rounded,
        AppTab.activity => Icons.receipt_long_rounded,
        AppTab.budgets => Icons.account_balance_wallet_outlined,
        AppTab.goals => Icons.savings_outlined,
        AppTab.analysis => Icons.insights_rounded,
      };
}

class AppTabNavigationBar extends StatelessWidget {
  const AppTabNavigationBar({
    super.key,
    required this.selectedTab,
    required this.onSelected,
  });

  final AppTab selectedTab;
  final ValueChanged<AppTab> onSelected;

  @override
  Widget build(BuildContext context) => NavigationBar(
        selectedIndex: AppTab.values.indexOf(selectedTab),
        onDestinationSelected: (index) => onSelected(AppTab.values[index]),
        destinations: [
          for (final tab in AppTab.values)
            NavigationDestination(
              icon: Icon(tab.icon),
              label: tab.label,
            ),
        ],
      );
}
