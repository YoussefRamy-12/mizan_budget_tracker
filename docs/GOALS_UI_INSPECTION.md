# Savings Goals UI — Inspection Findings (Part 2)

**Inspection base:** `main` after PR #26 merge, commit `e17132f608c9b02467a3593659a5dbde905883e3`.
**Feature branch:** `feat/goals-ui`, created from that exact main commit.
**Scope:** presentation and navigation only. No schema, storage, repository, calculator, or dependency changes are planned.

## 1. Part 1 data-layer contract

Reviewed:
- `lib/features/goals/domain/entities/goal.dart`
- `lib/features/goals/domain/repositories/goal_repository.dart`
- `lib/features/goals/data/repositories/goal_repository_impl.dart`
- `lib/features/goals/domain/services/goal_calculator.dart`
- `lib/features/goals/presentation/providers/goal_providers.dart`
- `docs/GOALS_DATA_LAYER.md`

Findings:
- A sinking fund is a `Goal` with a non-null `targetDate`; there is one goal model and no contribution ledger.
- Goal contributions are ordinary expense transactions carrying `goalId`; saved progress and monthly contributions are derived from transactions.
- `GoalRepository` supports create, update, delete/detach, archive/unarchive, and contribution creation.
- `allGoalProgressProvider` includes archived goals; `activeGoalProgressProvider` filters them out. The clock is injectable through `goalClockProvider`.
- `GoalProgress` supplies saved/remaining piastres, clamped progress fraction, completion, months left, suggested monthly piastres, this-month contribution, status, resolved category, and contribution availability.
- Status precedence is completed, no-date, overdue, then on-track/behind. The presentation layer must explicitly decide how the data-layer `noDate` state is labelled; the requested four UI labels do not include a separate no-date label.
- Saving categories are derived from `settings.plan.buckets` entries whose type is `saving`, preserving bucket/category order. If none exists, progress has no resolved category and contributions are disabled.
- Deleting a goal detaches its transactions by clearing `goalId`; it does not delete those transactions.
- Money remains integer piastres. The goal model permits the safe-integer ceiling, while the requested UI input is deliberately capped at EGP 1,000,000.

## 2. Navigation and dashboard pattern

Reviewed:
- `lib/app/home_shell.dart`
- `lib/features/dashboard/presentation/pages/dashboard_page.dart`

Findings:
- `HomeShell` owns the selected tab through `currentTabProvider` and keeps parallel page, top-bar title, wide-screen side-nav, and compact-screen `NavigationBar` definitions.
- Existing tab order is Overview, Transactions, Budgets, Analysis, Recurring. The Goals destination must be inserted consistently in each representation and the FAB visibility/index logic must be checked after changing the tab count.
- The dashboard is a `ConsumerWidget` composed from shared `GlassCard`, `SectionHeader`, and theme-aware widgets. A goals summary belongs near the top-level dashboard content and should navigate by updating `currentTabProvider`.
- Dashboard cards currently use theme colors and existing shared components; new UI should use `Theme.of(context).colorScheme` and design tokens rather than adding raw colors/sizes.

## 3. Quick Add amount input and contribution UX

Reviewed:
- `lib/features/transactions/presentation/dialogs/quick_add_sheet.dart`
- `lib/features/transactions/domain/services/quick_add_amount_parser.dart`
- `lib/core/strings/app_strings.dart`

Findings:
- Quick Add uses a scroll-controlled, safe-area modal bottom sheet with keyboard-inset padding, a constrained maximum height, and a regular numeric/decimal TextField (not a custom keypad widget).
- `QuickAddAmountParser` is the shared parser to reuse. It performs integer-only piastre conversion, accepts Arabic-Indic and Eastern Arabic digits, Arabic decimal/grouping separators, valid thousands grouping, up to two decimal places, and caps input at EGP 1,000,000.
- The existing sheet validates inline, retains controller text, guards submission synchronously with `_isSaving`, and offers a five-second Undo snackbar that deletes the exact transaction ID.
- The goal contribution sheet should preserve those interaction safeguards while calling `GoalRepository.addContribution`, then invalidate goal progress and transaction providers. Undo must target only the created contribution ID.

## 4. Design system and strings

Reviewed:
- `lib/core/theme/app_design_tokens.dart`
- `lib/core/theme/app_theme.dart`
- `lib/core/widgets/glass_card.dart`
- `lib/core/widgets/section_header.dart`
- `lib/core/strings/app_strings.dart`

Findings:
- Design tokens define spacing, radii, motion, sheet height, and icon sizes. Theme color roles are exposed through the active ColorScheme.
- Shared cards and section headers are the established composition primitives.
- UI copy is centralized in `AppStrings`; new user-facing copy should be added there as complete phrases, with plural-aware helpers where counts are displayed. Avoid sentence-fragment concatenation.
- Existing tap-target defaults are padded, but new interactive controls still need explicit minimum 48 px constraints where needed.

## 5. Bucket category representation and budget-plan route

Reviewed:
- `lib/features/onboarding/presentation/dialogs/budget_plan_management_dialog.dart`
- `lib/features/onboarding/presentation/providers/quick_setup_providers.dart`
- `lib/features/budgets/presentation/pages/budgets_page.dart`
- `lib/features/categories/presentation/providers/category_providers.dart`

Findings:
- Bucket membership/type is stored in the plan settings map, not on `BudgetCategory`. Saving category IDs are the category IDs in plan buckets with `type == 'saving'`, filtered against current categories.
- The existing budget-plan management entry point is the top-bar menu action `budget_plan`, which opens `BudgetPlanManagementDialog.show(context, ref)`. It is the appropriate recovery path when no saving bucket category exists.
- Category list data is exposed by `categoryListNotifierProvider`; storage changes are observed by the existing providers.

## 6. Scope and implementation constraints

- Keep this branch limited to goal presentation, the navigation/dashboard integration, strings, and tests/snapshots.
- Do not alter schema v5, the storage key, the data-layer rules, backup behavior, or the repository/calculator contracts.
- Add no package dependencies. Use fake goals/transactions and a fixed injected clock in tests and snapshots.
- No production refactors or testability seams outside the feature scope are authorized.
