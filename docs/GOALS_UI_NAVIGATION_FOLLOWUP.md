# Goals UI Follow-up — Navigation and Regression Inspection

**Inspected PR head:** `505e9d95b366fce46362facf51ffe139e0c0b556`
**Base:** `main` at `e17132f608c9b02467a3593659a5dbde905883e3` (the PR base and current main head at inspection)
**Scope:** requested navigation change and additional goals regression coverage. No production edits are included in this inspection commit.

## Navigation findings

- `lib/app/home_shell.dart` owns the current destination as `StateProvider<int>`, creates six pages, and mirrors those six destinations in the phone `NavigationBar` and wide side navigation.
- The current order is Home/Overview, Activity/Transactions, Budgets, Goals, Analysis, Recurring. The recurring page is still hosted as the sixth shell page.
- Dashboard navigation callbacks write integer literals for Activity and Goals. The top-bar title list and side-navigation arrays are positional and include Recurring.
- The shell's floating-action-button visibility also depends on a numeric tab comparison.
- The existing top-right `PopupMenuButton` is the appearance/information menu (theme, budget plan, export, About). It is the available profile-menu surface for a pushed Recurring Bills destination.
- `lib/features/budgets/presentation/pages/budgets_page.dart` currently has no recurring entry or navigation callback.
- `RecurringPage` and recurring providers already exist. The shell performs recurring catch-up on startup/resume; this follow-up must retain that lifecycle behavior and leave the recurring page's due-soon presentation untouched.

## Tests and snapshots

- `test/widget/goals/goals_ui_test.dart` currently uses a fake goal repository for UI tests. It has partial coverage for name/amount validation, contribution creation/Undo, deletion/detachment, and dashboard summary visibility.
- The existing storage abstraction is `BudgetStorageBackend`, declared in `lib/features/shared/data/data_sources/budget_storage_data_source.dart`; `SharedPreferencesBudgetDataSource.withBackend` allows an in-memory backend without changing production code.
- The goal repository implementation is `lib/features/goals/data/repositories/goal_repository_impl.dart`; its delete operation clears only `goalId` while copying the existing transactions.
- `test/ui_snapshots/ui_snapshot_test.dart` currently uses five fixed viewports: phone dark, phone light, phone at 200% text scale, tablet dark, and desktop dark. Its shell helpers select tabs using integer arguments and positional label lists; these must move to `AppTab`.
- The snapshot harness already uses fixed date fixtures and fake category/transaction notifiers. New navigation scenarios should use the same deterministic setup.

## Required implementation boundaries

1. Introduce `AppTab` as the selected-destination type and use it consistently in the provider, shell, dashboard navigation callback, top-bar title mapping, and snapshot harness.
2. Keep only Home, Activity, Budgets, Goals, and Analysis in both shell navigation layouts.
3. Present Recurring Bills as a pushed `RecurringPage` route from the Budgets page and the existing top-right profile/appearance menu. Do not change recurring generation, catch-up, or due-soon logic.
4. Add tests for all user-specified validation, contribution, undo expiry, repository deletion, dashboard navigation, and responsive navigation requirements. Do not weaken existing assertions.
5. Refresh deterministic snapshot scenarios for the five-destination navigation, Budgets recurring entry, and profile menu across the existing five viewports.

## Files inspected

- `lib/app/home_shell.dart`
- `lib/features/dashboard/presentation/pages/dashboard_page.dart`
- `lib/features/budgets/presentation/pages/budgets_page.dart`
- `lib/features/recurring/presentation/pages/recurring_page.dart`
- `lib/features/goals/presentation/pages/goal_form_page.dart`
- `lib/features/goals/presentation/sheets/goal_contribution_sheet.dart`
- `lib/features/goals/presentation/pages/goal_detail_page.dart`
- `lib/features/goals/data/repositories/goal_repository_impl.dart`
- `lib/features/shared/data/data_sources/budget_storage_data_source.dart`
- `test/widget/goals/goals_ui_test.dart`
- `test/ui_snapshots/ui_snapshot_test.dart`
