# Mizan — Flutter Web Budget Tracker

Mizan is a responsive, local-first personal budget tracker built with Flutter Web. It tracks EGP income and expenses, category budgets, monthly summaries, and spending analysis.

## Features

- Adaptive light, dark, and system themes
- Dashboard, transaction activity, category budgets, and analysis
- Income and expense transactions with EGP amounts
- Customizable expense categories and per-category budget limits
- JSON backup export and validated restore (backup formats v1 and v2)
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

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release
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

- The SharedPreferences key remains `mizan_budget_state_v1`; the payload itself is now storage schema v2.
- Schema v2 stores transaction `amount` and category `monthlyLimit` as integer piastres (100 piastres = EGP 1).
- Existing v1 payloads without `schemaVersion` are migrated from EGP numeric values. The original raw JSON is preserved once in `mizan_budget_state_v1_pre_v2_snapshot` before the migrated payload is written.
- Budget limits belong to categories, not individual months. A category has one current limit; historical months are compared against that same current limit. Limits are not snapshotted per month.
- Each browser tab uses the same origin/profile storage. Other tabs receive storage-change notifications and reload state, but simultaneous writes are not protected by an atomic cross-tab lock.

See [Architecture](docs/ARCHITECTURE.md), [storage migration and rollback](docs/storage_v2_migration_and_rollback.md), and the [manual QA checklist](docs/MANUAL_QA_CHECKLIST.md).

## Source layout

- `lib/app/`: app composition and responsive navigation shell
- `lib/core/`: shared errors, constants, theme, formatting, and money primitives
- `lib/features/`: feature-oriented presentation, domain, and data layers (about, data protection, dashboard, transactions, categories, budgets, analytics, backup)
- `test/`: unit and widget regression tests
- `docs/`: architecture, migration, and manual verification notes
