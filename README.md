# Mizan — Flutter Web Budget Tracker

A responsive glassmorphic budget tracker built with Flutter Web.

## Included
- Adaptive light, dark, and system themes
- Dashboard with income, expenses, remaining budget, and net cash flow
- One-tap category quick actions for everyday expenses
- Income and expense transaction entry
- Transaction history with income/expense filters and delete action
- Customizable category names and monthly budget limits
- Monthly budget overview
- Budget analysis with spending breakdown, savings rate, daily average, and projected spending
- Local persistence using `shared_preferences` (browser local storage on Flutter Web)

## Run locally
Install Flutter 3.24+ and enable web support, then:

```bash
flutter pub get
flutter run -d chrome
```

## Build for production

See [Firebase Hosting deployment instructions](docs/DEPLOYMENT_FIREBASE.md) for project setup, the correct root base href, build/deploy commands, and cache behavior.

```bash
flutter build web --release --base-href /
```

The output is created in `build/web/` and is published with `firebase deploy --only hosting`.

## Notes
- This app stores data in the current browser profile on the current device. It does not sync across browsers/devices and clearing browser site data may erase transactions.
- A small set of sample transactions is created on first launch to demonstrate the dashboard. Delete those sample entries from Activity if you prefer to start clean.
- All calculations use the selected month in the top bar. Category budgets are monthly limits.

## Architecture refactoring materials

- `docs/MIZAN_ARCHITECTURE_REFACTORING_PROMPT.md` contains the supplied controlled-refactoring instructions.
- `docs/ARCHITECTURE_AUDIT.md` records the initial audit of this ZIP and the verification limitations. The source code has not yet been refactored; approval is required before implementation.
