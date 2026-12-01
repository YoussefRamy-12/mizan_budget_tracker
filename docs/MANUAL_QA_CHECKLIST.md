# Mizan manual QA checklist

Use a non-production browser profile or disposable test origin for destructive tests. Record browser/version, OS, viewport, build/commit, and pass/fail notes for each run.

## 1. Browser and responsive coverage

Run the functional smoke tests in each browser below. Test both desktop and mobile-width viewports; on mobile, use responsive mode or a real device.

- [ ] Chrome desktop (for example, 1440 × 900)
- [ ] Chrome mobile width (for example, 390 × 844)
- [ ] Safari desktop (macOS; for example, 1440 × 900)
- [ ] Safari mobile (iOS Safari; for example, 390 × 844)
- [ ] Firefox desktop (for example, 1440 × 900)
- [ ] Firefox mobile width (Android Firefox or responsive viewport; for example, 390 × 844)

For each combination, verify app startup, dashboard rendering, navigation, transaction add/edit/delete, category editing, month navigation, backup dialog, and theme selection. Check for horizontal overflow, clipped dialogs, and inaccessible controls.

## 2. Two-tab editing

Use two tabs on the same deployed origin and in the same browser profile.

- [ ] Open Tab A and Tab B; confirm both show the same starting categories and transactions.
- [ ] Add an expense in Tab A; confirm Tab B refreshes without a manual reload.
- [ ] Add income in Tab B; confirm Tab A refreshes and retains the expense.
- [ ] Change a category name or limit in Tab A; confirm Tab B refreshes.
- [ ] Add another transaction in Tab B; confirm Tab A retains the category change.
- [ ] Refresh both tabs and verify the persisted datasets match.
- [ ] Close and reopen one tab; confirm it loads the latest state.
- [ ] Perform near-simultaneous writes in both tabs and inspect for lost updates. Record any race. Storage events and reloads do not provide an atomic cross-tab lock, so this is a known concurrency boundary rather than a guaranteed conflict-free scenario.

## 3. Backup export, restore, and undo restore

- [ ] Create a known dataset with at least two categories, one income, and multiple expenses (include a fractional EGP amount).
- [ ] Export a JSON file. Confirm the download completes and the JSON envelope has `version: 2`, `app: "mizan"`, `exportedAt`, and `data`.
- [ ] Inspect the exported JSON: category `monthlyLimit` and transaction `amount` values are integer piastres, not decimal EGP.
- [ ] Export using Copy JSON and confirm the clipboard content is equivalent to the downloaded backup.
- [ ] Change or remove records, then restore the exported file. Confirm the preview counts are correct and the restored categories and transactions exactly match the backup.
- [ ] Confirm restore replaces the full dataset rather than merging with existing records.
- [ ] **Undo restore (manual recovery workflow):** before testing restore, export the current dataset as a separate pre-restore backup. Restore a different backup, then restore the pre-restore backup. Confirm the original dataset returns.
- [ ] Confirm a v1 backup can be validated and imported, and that it is converted to the v2 in-memory/storage representation.
- [ ] Try malformed JSON, unsupported version, duplicate IDs, and an expense referencing a missing category. Confirm validation rejects each file without changing the current dataset.

Note: the current UI does not provide a one-click Undo Restore action. The supported recovery method is to export the pre-restore state first and restore that backup afterward.

## 4. File picker cancellation

- [ ] Open Backup & Restore → Restore Backup → Choose backup file.
- [ ] Cancel/close the native file picker without selecting a file.
- [ ] Confirm the dialog remains usable, no validation error appears, the processing indicator stops, and the existing data remains unchanged.
- [ ] Repeat on Chrome, Safari, and Firefox where available; browser file-picker cancellation behavior can differ.

## 5. Clearing site data and recovery warning

Use only disposable test data.

- [ ] Create a transaction and confirm it survives a normal reload.
- [ ] Export a backup and store it outside the browser profile.
- [ ] Clear site data/local storage for the test origin.
- [ ] Reload Mizan. Confirm the previous local transactions are gone and first-launch seed data is shown (if that is the current first-run behavior).
- [ ] Restore the saved backup and confirm the dataset returns.
- [ ] Confirm README/About copy clearly warns that clearing browser site data can erase the only local copy and recommends regular exports.

## 6. Storage schema v1 → v2 migration

Use a disposable browser profile or test origin. Do not run this against personal/production data.

1. Open Mizan on the test origin, then open browser DevTools → Application (Chrome/Edge) or Storage (Firefox) → Local Storage → the Mizan origin.
2. Set the key `flutter.mizan_budget_state_v1` to the following **v1 payload** (no `schemaVersion`; monetary values are EGP numbers):

```json
{
  "categories": [
    {
      "id": "food",
      "name": "Food",
      "iconCode": 0,
      "colorValue": 4280391411,
      "monthlyLimit": 1500.75
    },
    {
      "id": "transport",
      "name": "Transport",
      "iconCode": 0,
      "colorValue": 4283215696,
      "monthlyLimit": 800
    }
  ],
  "transactions": [
    {
      "id": "v1-expense-1",
      "title": "Groceries",
      "categoryId": "food",
      "amount": 125.5,
      "type": "expense",
      "date": "2026-11-12T12:00:00.000",
      "note": "v1 migration test"
    },
    {
      "id": "v1-income-1",
      "title": "Salary",
      "categoryId": "income",
      "amount": 10000,
      "type": "income",
      "date": "2026-11-01T09:00:00.000",
      "note": ""
    }
  ]
}
```

3. If a previous test created `flutter.mizan_budget_state_v1_pre_v2_snapshot`, remove that snapshot key in this disposable profile so this run exercises first-migration snapshot creation.
4. Reload the app. Confirm the records load and monetary values display as EGP 1,500.75 limit, EGP 125.50 expense, and EGP 10,000 income.
5. Inspect local storage. Confirm the primary payload now has `"schemaVersion": 2`, and `monthlyLimit` / `amount` are integers in piastres (150075, 12550, and 1000000).
6. Confirm `flutter.mizan_budget_state_v1_pre_v2_snapshot` exists and contains the exact original v1 JSON string (including the original decimal values).
7. Reload again. Confirm no second migration occurs and the data remains unchanged.
8. Confirm an invalid v1 payload or failed snapshot write does not overwrite the original primary payload.

## 7. EGP amount parsing and precision

Test transaction entry and display using the exact values below. Use the locale/input behavior intended by the UI; the parser currently removes commas as grouping separators.

- [ ] Enter `12,50` and verify whether it is accepted as 1250 EGP or rejected/normalized according to the current input validator. **Important:** with the current `MoneyUnits.parseEgp`, commas are stripped, so `12,50` is interpreted as `1250`, not 12.50. Treat this as an explicit behavior/defect check, not an assumption that comma is a decimal separator.
- [ ] Enter `1,234.50`; confirm it is interpreted as EGP 1,234.50 (123450 piastres).
- [ ] Enter `12.50`; confirm it is stored as 1250 piastres and displayed as EGP 12.5 or the app's equivalent formatting.
- [ ] Enter a whole amount such as `100`; confirm it is stored as 10000 piastres.
- [ ] Verify totals and category spending remain exact after adding many small fractional transactions.

## 8. Month navigation and category budget semantics

- [ ] Navigate backward from January to December of the previous year.
- [ ] Navigate forward from December to January of the next year.
- [ ] Verify year and month labels, selected-month transaction filtering, and monthly calculations.
- [ ] Add transactions on the last day of one month and first day of the next; confirm each appears only in its correct month.
- [ ] Set a category limit, record spending in an older month, then change the category limit.
- [ ] Revisit the older month. Confirm the historical spending is compared against the **current category limit**. Limits are per category, not stored per month; historical months do not retain the old limit.

## 9. Light and dark themes

- [ ] Select Light theme and inspect dashboard, transactions, budgets, analysis, dialogs, inputs, and navigation.
- [ ] Select Dark theme and inspect the same surfaces for readable text, borders, charts, dialogs, and controls.
- [ ] Select System theme and change the OS/browser appearance; confirm the app follows it.
- [ ] Reload and confirm the expected theme preference persists if supported by the current theme provider.

## 10. 200% text scaling / accessibility

- [ ] Set browser text scaling/zoom to 200% (use OS text scaling on mobile where available; browser zoom is not identical to Flutter text scaling).
- [ ] Inspect dashboard cards, transaction rows, category dialogs, backup/restore dialog, navigation, and About screen.
- [ ] Confirm labels wrap rather than clip, buttons remain reachable, dialogs can scroll, and there is no horizontal overflow.
- [ ] Complete one transaction and one backup restore at 200% scaling.
