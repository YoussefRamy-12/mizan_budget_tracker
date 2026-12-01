# Mizan manual two-tab storage verification

Open the same Mizan origin in two tabs using the same browser profile.

1. Open Tab A and Tab B; confirm matching transactions and category limits.
2. Add an expense in Tab A; confirm Tab B refreshes without manual reload.
3. Add income in Tab B; confirm Tab A refreshes and retains the expense.
4. Change a category limit in Tab A; confirm Tab B refreshes.
5. Add another transaction in Tab B; confirm Tab A retains the category change.
6. Refresh both tabs; confirm identical persisted state.
7. Close one tab, write in the other, reopen the closed tab; confirm latest data loads.
8. If practical, simulate browser storage pressure; verify the save error recommends exporting a backup.
9. Perform near-simultaneous writes in both tabs and check for lost updates. Storage events plus reload are not atomic compare-and-swap; if this reproduces lost updates, stronger coordination is required.

Expected: external storage events refresh Riverpod state; each repository read-modify-write starts with a SharedPreferences reload performed by loadState().
