# SnackBar Action Audit — Initial Findings

Audit base: `main` at `1bc0ffb879eee399962a6092932763f574528112` (PR #27 merge commit). The complete `lib/` Dart source tree (116 files) was inspected for `SnackBarAction` call sites; exactly the three entries below were found. The audit document was committed before production changes as required.

## Action-bearing SnackBars identified

| File | Flow | Intended duration | Auto-dismissed before this task? | Finding |
|---|---|---:|---|---|
| `lib/features/transactions/presentation/dialogs/quick_add_sheet.dart` | Quick Add save / Undo | 5 seconds | No | Explicit 5-second duration, but Flutter's action-bearing SnackBar defaults to persistent. |
| `lib/features/transactions/presentation/pages/transactions_page.dart` | Transaction delete / Undo | 6 seconds | No | Explicit 6-second duration, but action-bearing SnackBar defaults to persistent. |
| `lib/features/goals/presentation/pages/goal_detail_page.dart` | Goal contribution / Undo | 5 seconds | Yes | PR #27 already set `persist: false`; this is the reference behavior to retain. |

All Undo durations are at least five seconds. The shared helper added in the implementation phase defaults to five seconds and rejects shorter durations at runtime (including release builds).

## Related flows checked

- Paste-to-parse: the successful batch-save SnackBar in `paste_message_dialog.dart` has no `SnackBarAction`; it is not an Undo action and is not part of this fix.
- Backup restore: “Undo last restore” is a persistent page-level button backed by the restore snapshot, not a SnackBar action. Restore success/failure SnackBars have no actions.
- Recurring: delete is a confirmation-dialog flow; no action-bearing SnackBar was found in `recurring_page.dart`.
- Goal deletion: confirmation flow; no action-bearing SnackBar. Goal contribution Undo is listed above.
- Quick Add Undo failure, restore errors, and other informational SnackBars are actionless.

## Existing immediate-Undo coverage

- `test/widget/quick_add_sheet_test.dart`: `amount followed by one category tap saves and offers undo` (kept unchanged).
- `test/widget/goals/goals_ui_test.dart`: `detail shows contribution and Undo removes exactly that ID` (kept unchanged).
- `test/unit/transaction_undo_test.dart`: repository/notifier restore semantics are covered, but this does not exercise the TransactionsPage SnackBar UI or its timeout.

The transaction delete UI had no existing immediate-Undo widget test; implementation adds one alongside its expiry test.

## Implementation and test coverage

- Added `lib/core/widgets/undo_snack_bar.dart`, a shared helper that always sets `persist: false`, preserves each flow's intended duration, and enforces a minimum five-second Undo window.
- Migrated all three action-bearing SnackBars to the helper. Quick Add remains five seconds, transaction delete remains six seconds, and goal contribution remains five seconds.
- Added fake-async widget coverage for Quick Add expiry and transaction delete expiry. The existing goal contribution expiry test already verifies the Undo action disappears and the contribution remains saved.
- Existing immediate-Undo tests remain unchanged: `amount followed by one category tap saves and offers undo` and `detail shows contribution and Undo removes exactly that ID`. Added `transaction delete Undo works immediately` because no TransactionsPage immediate-Undo widget test existed.
- Added `Undo SnackBars reject durations shorter than five seconds` to protect the accessibility minimum.
