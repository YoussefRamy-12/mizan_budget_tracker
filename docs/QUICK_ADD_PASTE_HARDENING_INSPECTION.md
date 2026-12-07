# Quick Add and Paste-to-Parse Hardening — Initial Inspection

Inspection base: `main` at `20dc0b87ec79cd6adf60682ba02e6ac97ed0c9f7` (after PR #23 merged).

This inspection was completed before implementation changes. No application code or test expectations were changed as part of this inspection.

## 1. Quick Add single-shot save

- The Quick Add sheet's category chips call `_save(category)`.
- `_save` validates the amount, sets `_isSaving = true`, and then awaits `TransactionListNotifier.addTransaction`.
- The amount field and category chips are disabled from the rebuilt widget while `_isSaving` is true.
- There is no synchronous entry guard at the top of `_save`. A second callback invoked before Flutter rebuilds can therefore enter the method while the old chip callback is still installed.
- The notifier returns `Future<bool>`, but Quick Add currently ignores the returned boolean and proceeds as if the save succeeded. The catch path does re-enable controls after thrown failures.
- Existing Quick Add widget tests cover a single successful category tap, amount validation, preview states, and keyboard layout. They do not cover rapid taps or a failed notifier save.

## 2. Quick Add amount parsing

- `QuickAddAmountParser` normalizes Arabic-Indic and Eastern Arabic/Persian digits.
- It currently maps Arabic decimal separator `٫` to a dot and maps every comma to a dot. It does not recognize Arabic thousands separator `٬`.
- Consequently, a lone comma followed by exactly three digits is not treated as grouping, and grouped formats with both separators are not normalized as grouping-plus-decimal formats by this parser.
- Existing tests cover decimal point/comma, Arabic decimal separator, rejection of a third decimal, malformed values, and the EGP 1,000,000 cap.
- Implementation must preserve one/two-digit decimal commas, recognize the specified grouping cases, and retain integer-piastres arithmetic and the existing cap.

## 3. Paste dialog and snapshots

- `PasteMessageDialog` keeps raw input in a transient controller, parses it, and clears that controller immediately. Only extracted fields are retained for review.
- Multi-message results are reviewed sequentially; the dialog displays the progress banner and saves each item explicitly.
- The existing widget tests cover a single expense confirmation, low-confidence direction warning, foreign-currency warning, saved-transaction duplicate warning, clipboard denial, multi-message sequencing, and discard confirmation.
- The UI snapshot suite currently registers `quick_add_expense_sheet`, but no paste-dialog review scenarios.
- Snapshot tests use a fixed clock of 2026-03-15 10:00 and five viewport configurations: phone dark, phone light, phone at 200% text, tablet dark, and desktop dark. New paste scenarios should use only synthetic messages already represented in the test corpus and be captured at all five viewports.

## 4. Duplicate detection

- The paste dialog's duplicate check compares the current expense draft against persisted expense transactions.
- It requires equal amount and calendar date, then requires equal notes or containment similarity (with a three-character minimum); two empty notes also match.
- It does not independently compare the current draft against earlier parsed-but-unsaved items in the same paste.
- Existing widget coverage checks a match against an already-saved transaction with the same amount/date and similar note. It does not explicitly test different-amount items in one paste or identical amount/date items within one paste.

## 5. Balance phrasing

- `BankMessageParser` excludes a balance value only when the value begins immediately after a recognized balance keyword plus a narrow bridge.
- The bridge currently allows whitespace, at most one optional `is` or `now`, an optional currency marker, and optional punctuation.
- The existing regression corpus covers direct English and Arabic balance-before/after cases and existing fixtures with directly attached balance values.
- Phrasing such as `after this transaction is`, `Current balance:`, `is now`, and Arabic intervening words such as `بعد العملية` are not all represented by the current direct bridge. New tests will be added first; parser changes will be limited to cases those tests demonstrate are unsafe.
- Balance exclusion will remain in the parser's amount-candidate filtering stage, separate from merchant extraction. Existing expectations must remain unchanged.

## Constraints

No new feature, dependency, persistence/schema change, or real bank message is in scope. New test messages and snapshot content must be synthetic. The parser's privacy behavior and explicit user confirmation flow must remain intact.
