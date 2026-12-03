# Mizan — Flutter Web Budget Tracker

Mizan is a responsive, local-first personal budget tracker built with Flutter Web. It tracks EGP income and expenses, category budgets, monthly summaries, and spending analysis.

## Features

- Adaptive light, dark, and system themes
- Dashboard, transaction activity, category budgets, and analysis
- Income and expense transactions with EGP amounts
- Customizable expense categories and per-category budget limits
- Mandatory first-launch Quick Setup with resumable local draft progress and budget plans
- JSON backup export and validated restore (backup formats v1, v2, v3, and v4)
- About screen showing the app version and local-data privacy statement
- Local persistence with SharedPreferences (browser local storage on Flutter Web)
- Multi-tab change notifications within the same browser profile and origin

## Privacy and data ownership

**All data stays on your device.** Mizan stores budget data in the current browser profile's local storage. It does not send financial records to a Mizan server or sync them between devices or browsers.

This also means your data is not protected by a cloud copy. Clearing this site's browser data, removing the browser profile, or losing access to the device can permanently erase your records. Export backups regularly and keep them somewhere safe.

## Requirements

- Flutter SDK compatible with the Dart constraint in `pubspec.yaml` (Dart `>=3.3.0 <4.0.0`)
- Flutter Web enabled

## Run locally

```bash
flutter pub get
flutter run -d chrome
```

## Verify and build

Run the repository's full verification flow from PowerShell (requires Flutter, Dart, PowerShell 7, and network access for the snapshot font on first run):

```powershell
./scripts/verify.ps1
```

The script runs dependency resolution, formatting, analysis, unit/widget tests, downloads the IBM Plex Sans snapshot font when missing, runs the tagged UI snapshot regression suite with `--update-goldens` (and writes the audit reports), builds Flutter Web in release mode, and reports gzip transfer sizes. To run only the UI snapshot suite:

```powershell
./scripts/ensure_snapshot_font.ps1
flutter test test/ui_snapshots/ui_snapshot_test.dart --tags=ui-snapshot --update-goldens --reporter expanded
```

The production site is generated in `build/web/`.

## Deploy

Deploy the contents of `build/web/` to a static web host. For a Vercel deployment:

1. Build the app locally with `flutter build web --release`.
2. Create or open the Vercel project for this repository.
3. Set the deployment output to the generated `build/web` directory. If the build is performed in CI, ensure the Flutter SDK is installed before running `flutter pub get` and `flutter build web --release`.
4. Deploy the generated static files and open the resulting URL.
5. Verify the deployed app can create a transaction, reload it from local storage, export a JSON backup, and restore a backup.

For Netlify, Cloudflare Pages, or another static host, use the same Flutter build and publish `build/web/`. Do not deploy the repository root as the static output directory.

## Important data model behavior

- The SharedPreferences key remains `mizan_budget_state_v1`; the payload itself is now storage schema v4 and includes setup settings and recurring rules.
- Schema v2 stores transaction `amount` and category `monthlyLimit` as integer piastres (100 piastres = EGP 1).
- Existing v1 payloads without `schemaVersion` are migrated from EGP numeric values; existing v2 payloads are upgraded through v3 to v4, and existing v3 payloads are migrated to v4. A pre-v4 snapshot is written before the primary payload is changed. Existing payload presence auto-completes setup only during v2 → v3 migration.
- Budget limits belong to categories, not individual months. A category has one current limit; historical months are compared against that same current limit. Limits are not snapshotted per month.
- Each browser tab uses the same origin/profile storage. Other tabs receive storage-change notifications and reload state, but simultaneous writes are not protected by an atomic cross-tab lock.

See [Architecture](docs/ARCHITECTURE.md), [storage migration and rollback](docs/storage_v2_migration_and_rollback.md), and the [manual QA checklist](docs/MANUAL_QA_CHECKLIST.md).

## Source layout

- `lib/app/`: app composition and responsive navigation shell
- `lib/core/`: shared errors, constants, theme, formatting, and money primitives
- `lib/features/`: feature-oriented presentation, domain, and data layers (about, onboarding, budget plans, data protection, dashboard, transactions, categories, budgets, analytics, backup)
- `test/`: unit and widget regression tests
- `docs/`: architecture, migration, and manual verification notes


## Quick Setup

A new browser starts with no demo records and must complete Quick Setup before reaching the dashboard. Setup is local to that browser profile; there is no login or backend. The wizard stores draft progress between steps and writes categories, category limits, the selected plan, and setup completion in one final state save. Existing v2 installations are marked complete during the one-time v2 → v3 migration; v3 → v4 preserves existing settings and adds an empty recurring-rule list. After migration, `settings.setupCompleted` alone controls the first-launch gate.

Budget plans can be exported separately from full backups. Saving and Investments buckets are classified as saving contributions for analytics; Needs, Wants, and Giving are spending allocations.
