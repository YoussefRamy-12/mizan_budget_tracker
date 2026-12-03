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
- [ ] **Undo restore:** perform a restore, then use the in-app Undo last restore action. Confirm the original pre-restore dataset returns and the snapshot is consumed.
- [ ] Confirm a v1 backup can be validated and imported, and that it is converted to the current in-memory/storage representation.
- [ ] With one or more recurring rules present, import a v1/v2/v3 backup. Confirm a safety snapshot is saved before a second confirmation dialog appears, and the dialog states the exact number of recurring rules that will be removed.
- [ ] Confirm the legacy restore. Verify recurring rules are cleared, restored categories/transactions/settings match the backup, and the undo snapshot contains the pre-restore recurring rules.
- [ ] Repeat the legacy restore and cancel at the second confirmation. Verify categories, transactions, and recurring rules remain unchanged and the temporary confirmation snapshot is discarded.
- [ ] Try malformed JSON, unsupported version, duplicate IDs, and an expense referencing a missing category. Confirm validation rejects each file without changing the current dataset.

The restore flow stores a pre-restore snapshot before writing imported data. Test both automatic rollback after a simulated failed save and the in-app Undo last restore action.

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
- [ ] Reload Mizan. Confirm the previous local transactions are gone and the Quick Setup welcome screen appears with no demo categories or transactions.
- [ ] Restore the saved backup and confirm the dataset returns.
- [ ] Confirm README/About copy clearly warns that clearing browser site data can erase the only local copy and recommends regular exports.

## 6. Storage schema v1/v2 → v3 migration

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

3. If a previous test created `flutter.mizan_budget_state_v1_pre_v2_snapshot`, remove that snapshot key and `flutter.mizan_budget_state_v1_pre_v3_snapshot` in this disposable profile so this run exercises both migration snapshots.
4. Reload the app. Confirm the records load and monetary values display as EGP 1,500.75 limit, EGP 125.50 expense, and EGP 10,000 income.
5. Inspect local storage. Confirm the primary payload now has `"schemaVersion": 3`, and `monthlyLimit` / `amount` are integers in piastres (150075, 12550, and 1000000).
6. Confirm `flutter.mizan_budget_state_v1_pre_v2_snapshot` and `flutter.mizan_budget_state_v1_pre_v3_snapshot` exist and the pre-v2 snapshot contains the exact original v1 JSON string. The pre-v3 snapshot is taken before the v3 write.
7. Reload again. Confirm no second migration occurs and the data remains unchanged.
8. Confirm an invalid v1 payload or failed v2/v3 snapshot write does not overwrite the original primary payload.

## 7. EGP amount parsing and precision

Test transaction entry and display using the exact values below. Use the locale/input behavior intended by the UI; the parser must distinguish decimal-comma input from thousands separators; validate `12,50` as 12.50 EGP.

- [ ] Enter `12,50` and verify whether it is accepted as 1250 EGP or rejected/normalized according to the current input validator. **Required regression:** `12,50` must parse as 12.50 EGP (1,250 piastres).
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


## 11. Mandatory Quick Setup and schema v4

Use a disposable browser profile for every first-launch and migration case.

- [ ] Clear the Mizan origin's local storage completely and reload. Confirm the Quick Setup welcome screen appears, with no demo categories or demo transactions created.
- [ ] Confirm there is no Skip action. The dashboard is not reachable until the final save succeeds.
- [ ] Complete Welcome → Currency (EGP) → Monthly income → Choose plan → Customize → Review. Refresh after the Review step has been saved. Confirm the wizard resumes at the saved step and does not auto-complete.
- [ ] Confirm the five-bucket template is Needs 50%, Wants 15%, Savings 15%, Investments 15%, Giving 5%.
- [ ] Confirm Savings and Investments are saving-classified; Needs, Wants, and Giving are spending-classified.
- [ ] Create a custom plan. Add/remove/rename buckets and categories. Confirm the total percentage updates and Continue is disabled unless percentages are whole integers totaling exactly 100%.
- [ ] Edit category amounts on Review. Confirm each bucket's category amounts must sum exactly to its calculated amount and the full plan totals monthly income in integer piastres.
- [ ] Simulate a failed storage write on the final step. Confirm categories, limits, and setupCompleted are not partially committed; a visible error remains on the wizard.
- [ ] Complete setup successfully. Inspect the single schema v4 payload and confirm categories, limits, plan settings, and setupCompleted=true were committed together.
- [ ] Restore a valid backup from the first welcome screen. Confirm the existing validation, 10 MB limit, pre-restore snapshot, and rollback protection remain active; successful restore completes setup.
- [ ] Re-run Budget plan from the app menu with existing transactions. Confirm the preview offers merge/replace and that neither choice deletes transactions or leaves their category references invalid.
- [ ] Export a plan JSON and confirm it contains only planVersion, name, buckets, percentages, and optional suggested category names. Confirm it contains no income or transaction data.
- [ ] Import a valid plan and inspect its preview before applying. Reject >256 KB, >12 buckets, >30 suggested categories, names >40 characters, non-integer/out-of-range percentages, and totals other than exactly 100%.
- [ ] Confirm a schema v2 payload is snapshotted before migration and auto-completes setup based on payload presence even if its category list is empty.
- [ ] Confirm an existing schema v3 payload with setupCompleted=false always shows the wizard, even if categories or transactions are present.
- [ ] Confirm an unknown setupStep falls back to welcome.
- [ ] Confirm a schema version higher than 3 is rejected without changing the stored payload.
- [ ] From Budget plan, choose Recalculate limits from plan. Confirm old and proposed amounts are previewed, Cancel makes no changes, and Confirm applies the proposed limits in one save.
- [ ] Confirm backup v1 and v2 files still import; newly exported full backups use v3 and include settings.
- [ ] Record the Analytics savings rate before and after recording a transaction against a saving-classified category. Confirm planned limits alone do not increase the savings rate.


## 12. Recurring transactions

- [ ] Create a daily expense rule and confirm it posts one transaction per due calendar date when the app opens.
- [ ] Create weekly, monthly, and yearly rules; verify their anchors and intervals.
- [ ] Create a monthly rule starting on the 31st. Verify February clamps to its final day and March returns to the 31st. Repeat across leap and non-leap years.
- [ ] Close the app for several days, reopen, and confirm catch-up creates every missing occurrence up to today.
- [ ] Trigger catch-up twice and verify the deterministic rule/date transaction IDs prevent duplicates.
- [ ] Pause a rule, leave it paused across several due dates, resume it, and confirm only today's/future occurrences are posted; no paused-period backfill occurs.
- [ ] Set an end date and verify no occurrence is posted after it. Set a future start date and verify no early posting.
- [ ] Edit a rule after it has posted transactions. Confirm historical transactions remain unchanged and only future occurrences use the new values.
- [ ] Delete a rule and accept the default keep-posted-transactions action. Verify posted transactions remain. Repeat and choose to delete posted transactions.
- [ ] Verify the due-soon indicator appears only when the next occurrence is within the next seven calendar days.
- [ ] Open two tabs and trigger catch-up around the same time. Confirm deterministic occurrence IDs avoid duplicate rows; record any unrelated concurrent-write race because browser storage has no atomic cross-tab lock.
- [ ] Export a backup with recurring rules, restore it, and confirm rules and posted transaction metadata are retained. Import a v3 backup and confirm it remains valid with no recurring rules.
- [ ] Migrate a schema v3 payload. Confirm the exact pre-v4 snapshot is written before the primary payload changes, the new recurringRules array is empty, and repeated loads do not migrate again.
- [ ] Create more than 366 due occurrences for a rule. Confirm one run processes no more than 366 and a later run continues from the saved progress date.
