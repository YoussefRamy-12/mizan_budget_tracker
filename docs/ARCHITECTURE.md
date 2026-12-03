# Mizan architecture and data contract

This document describes the implementation based on `main`, including mandatory Quick Setup.

## Application structure

Mizan is a Flutter Web application using Riverpod for presentation state and dependency injection, with feature-oriented Clean Architecture boundaries.

```text
lib/
  main.dart
  app/
    app.dart
    home_shell.dart
    theme_provider.dart
  core/
    constants/
    errors/
    formatting/
    money/
    theme/
    widgets/
  features/
    about/
    analytics/
    backup/
    budgets/
    categories/
    dashboard/
    data_protection/
    shared/
    transactions/
```

- **Presentation** contains pages, dialogs, and Riverpod providers/notifiers.
- **Domain** contains entities, repositories/contracts, validation, and pure calculations.
- **Data** contains repository implementations and the SharedPreferences-backed storage data source.
- `main.dart` initializes Flutter and SharedPreferences, requests persistent browser storage where supported, configures global error handling, and injects preferences through `ProviderScope`.\n- `about/` provides the app version and local-data privacy statement. `data_protection/` provides browser persistence status and backup reminders.

## Persistence contract: storage schema v4

The storage adapter is `SharedPreferencesBudgetDataSource` in `lib/features/shared/data/data_sources/budget_storage_data_source.dart`.

| Item | Contract |
|---|---|
| SharedPreferences key | `mizan_budget_state_v1` (kept for compatibility) |
| Browser localStorage key | `flutter.mizan_budget_state_v1` |
| Payload version | `schemaVersion: 4` |
| v1 recovery snapshot key | `mizan_budget_state_v1_pre_v2_snapshot` |
| v1 browser snapshot key | `flutter.mizan_budget_state_v1_pre_v2_snapshot` |
| v2 → v3 recovery snapshot key | `mizan_budget_state_v1_pre_v3_snapshot` |
| pre-v4 recovery snapshot key | `mizan_budget_state_v1_pre_v4_snapshot` |
| Money unit | Integer piastres; 100 piastres = EGP 1 |

The primary payload is a JSON object containing `schemaVersion`, `categories`, `transactions`, `recurringRules`, and `settings`. The SharedPreferences key remains unchanged for compatibility.

- Each category stores `id`, `name`, `iconCode`, `colorValue`, and `monthlyLimit`. In schema v4, `monthlyLimit` is an integer count of piastres.
- Each transaction stores `id`, `title`, `categoryId`, `amount`, `type`, `date`, and `note`; recurring-posted transactions additionally store `recurringRuleId` and date-only `occurrenceDate`. In schema v4, `amount` is an integer count of piastres.
- Each recurring rule stores its stable ID, income/expense type, integer-piastres amount, category, title/note, frequency and interval, date-only start/end/progress dates, and paused state. Monthly rules retain the start-day anchor and clamp to the final day of shorter months.
- The data source validates IDs, non-empty required values, integer/non-negative category limits, positive integer transaction amounts, valid dates and types, unique IDs, and valid category references before saving/loading v2 data.
- The reserved income category ID is `income`; expense transactions must reference an existing category.

### v1, v2, and v3 migration

A payload with no `schemaVersion` is treated as schema v1. Its transaction amounts and category limits are EGP numeric values (legacy doubles), converted to integer piastres. The resulting v2 data is upgraded through v3 to v4 in the same load sequence.

Before replacing the primary payload, the adapter stores the exact original JSON string in the pre-v2 recovery snapshot for v1 migration, the v2 payload in `mizan_budget_state_v1_pre_v3_snapshot`, and the original pre-upgrade payload in `mizan_budget_state_v1_pre_v4_snapshot`. Existing snapshots are not overwritten. If snapshot persistence fails, migration stops rather than replacing the original value. The v3 → v4 migration preserves existing settings and adds an empty `recurringRules` list. During v2 → v3 only, the existence of the stored payload marks setup complete; this decision is not repeated for schema v3 or v4.

The snapshot is a one-time pre-migration recovery point, not a continuously updated backup. It does not contain later edits.

### Data-loss and rollback warning

Mizan is local-first and does not sync financial records to a server. Clearing site data, removing the browser profile, or losing the device can permanently remove the only copy of the data. Users should export backups regularly and store them separately.

Do not run a v1 application against a schema v2 payload: v1 code can interpret integer piastres as whole EGP. A rollback after users have made v2 changes requires exporting the latest v2 backup, converting it to v1 EGP numeric values, and restoring that converted data before deploying the old app. Restoring the migration snapshot alone returns to the pre-migration baseline and discards later changes. See [storage migration and rollback](storage_v2_migration_and_rollback.md).

## Backup file contract

Backup files are JSON and are separate from the local storage payload:

- **Backup v1**: accepted for import. It may use the versioned envelope `{ "version": 1, "app": "mizan", "exportedAt": "...", "data": { "categories": [...], "transactions": [...] } }`, or the legacy flat shape with top-level `categories` and `transactions`. Monetary values are EGP numeric values and are converted to piastres during import.
- **Backup v2**: legacy import format. It uses the versioned envelope with `version: 2`; category `monthlyLimit` and transaction `amount` are integer piastres.
- **Backup v3**: legacy import format. It uses the versioned envelope with `version: 3` and includes `settings` alongside categories and transactions.
- **Backup v4**: current export format. It includes `settings`, categories, transactions, and recurring rules.
- Unsupported versions, malformed records, duplicate IDs, invalid category references, invalid amounts, and incompatible app identifiers are rejected before restore.

Restore replaces the complete current categories and transactions dataset. It is not a merge operation. The app stores a pre-restore snapshot before applying an import, rolls back automatically if the write fails, and exposes an Undo last restore action while the snapshot remains available.

## Budget semantics

A budget limit is stored on each category as `monthlyLimitMinorUnits`. It is **per category, not per month**; no month identifier or monthly history is stored with the limit. The selected month filters the transactions used for that month's spending totals, while the category's current limit is used for the comparison.

Therefore, when viewing a historical month, Mizan compares that month's historical spending with the category's current limit. Editing a category limit changes the limit shown for all months, including historical months. Mizan does not preserve historical budget-limit snapshots.

## Single-tab and multi-tab behavior

### Single tab

A repository read-modify-write calls `loadState()`, and the storage data source calls `SharedPreferences.reload()` before reading the stored JSON. Writes serialize and validate the full schema v4 state to the same key.

### Multiple tabs

- Tabs on the same origin and in the same browser profile share the same browser localStorage data.
- `storageChangesProvider` listens for the browser `storage` event and filters for `flutter.mizan_budget_state_v1`; transaction and category notifiers listen to that stream and invalidate their state when another tab writes.
- When another tab changes that key, transaction and category Riverpod state is invalidated and reloaded.
- Repository mutations reload SharedPreferences before their read-modify-write, reducing stale-cache overwrites.
- The browser does not send a storage event back to the tab that performed the write; that tab updates its own state through its repository notifier.

**Concurrency limitation:** reload + storage events are not an atomic compare-and-swap or a cross-tab lock. Near-simultaneous writes can still race. The manual QA process explicitly tests this; do not describe the implementation as providing guaranteed conflict-free multi-tab writes.

## Privacy

**All data stays on your device.** Budget data is stored in browser-local storage for the current origin and browser profile. There is no application account or cloud synchronization in this implementation. A downloaded backup leaves the browser only when the user explicitly exports it.

## Deployment

1. Install a Flutter SDK compatible with the Dart SDK range in `pubspec.yaml` and enable web support.
2. Run `flutter pub get`.
3. Run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, and `flutter test`.
4. Build with `flutter build web --release`.
5. Publish the generated `build/web/` directory to a static host (Vercel, Netlify, Cloudflare Pages, or equivalent). If CI performs the build, install/configure Flutter in that CI job first; the host must publish the generated web directory, not the repository root.
6. After deployment, smoke-test local persistence, month navigation, theme switching, backup export, and backup restore on the deployed origin.

For rollback, follow the schema migration and rollback procedure above; never point a v1 release directly at a v2 dataset.

## CI verification

The release workflow resolves dependencies, formats Dart source, checks that formatting is stable, runs `flutter analyze`, executes `flutter test`, and builds the web release with `--base-href /`. The workflow commits formatter and lockfile updates to same-repository pull-request branches before running the remaining checks.


## Mandatory Quick Setup and settings

Schema v3 adds a separate `settings` object while retaining the `mizan_budget_state_v1` storage key. Settings include `setupCompleted`, `setupStep`, `monthlyIncomeMinor`, `currency` (EGP), the applied plan, and a resumable `draft`.

- A browser with no stored payload starts with empty categories and transactions and `setupCompleted: false`. Demo seed data is not created.
- Existing-user auto-completion runs only during the v2 → v3 migration and is based on the presence of the stored payload, not the number of categories or transactions.
- After migration, only `settings.setupCompleted` controls the app gate. Unknown setup steps normalize to `welcome`.
- Draft progress is saved between wizard steps. The final write persists categories, category limits, plan settings, and `setupCompleted: true` in one serialized state write.
- The loader and writer refuse to mutate payloads whose schema version is greater than the version understood by this release.
- The wizard uses integer piastres. Bucket and category allocations use largest remainder; manual category amounts must sum exactly to their bucket amount. Recalculating existing limits is an explicit preview-and-confirm action.
- Plan JSON is a separate versioned format from full backup JSON. Plan files contain no income or transaction data; optional bucket `type` preserves `spending` / `saving` classification across export and import.

### Bucket classification and analytics

Each plan bucket has a `type`: `spending` or `saving`. Needs, Wants, and Giving are spending buckets; Savings and Investments are saving buckets. The savings-rate metric uses actual expense transactions assigned to categories in saving-classified buckets divided by recorded income. It does not use planned limits as evidence of actual savings. Existing installations without a classified plan retain the legacy net-cash-flow savings-rate calculation until a plan is configured.

A successful backup restore writes settings with setup completed. Backup v1, v2, and v3 remain importable; newly exported full backups use v4 and include settings and recurring rules.


## Recurring transactions (schema v4)

Recurring rules are stored in the same serialized local state as categories and transactions. `lastPostedDate` and all rule schedule dates are calendar dates without a time component. The pure `RecurrenceEngine` receives an explicit `today` value, computes daily/weekly/monthly/yearly occurrences, clamps monthly anchors to the final day of short months, and caps catch-up at 366 occurrences per rule per run.

The repository creates deterministic transaction IDs from the rule ID and occurrence date. Re-running catch-up therefore skips an occurrence whose transaction already exists. Paused rules are skipped; resuming advances the progress cursor to yesterday so the app can post today's due occurrence without back-filling paused dates. Editing a rule advances the progress cursor to today/yesterday and does not rewrite already-posted transactions.

Flutter Web does not provide dependable background execution. Catch-up runs after the recurring provider loads on startup and when the app resumes. It does not run while every tab is closed. Multi-tab storage writes remain subject to the existing non-atomic read-modify-write limitation.
