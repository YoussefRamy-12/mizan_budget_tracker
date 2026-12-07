# Smart Category Memory — Step 0 Inspection

Inspected before implementation on `main` at `3408c0f2e6234a50e7465b66e28b29e75b60e158` (PR #24 was merged into this commit).

## Paste-dialog confirm screen

- `PasteMessageDialog` parses messages, clears the raw input immediately, and retains only parsed safe fields in widget state.
- On the confirm screen, the parsed merchant is copied into the editable `_noteController`; expense category selection is a `DropdownButtonFormField`.
- The current initial category is the first result from `quickAddSuggestedCategoriesProvider`, or the first active category as fallback. It does not consider the merchant/note.
- Saving is explicit through `_confirm`; the user can change direction, note, date, amount and category before saving. There is no category auto-save.
- The confirm screen uses `AppStrings` for labels/reasons and `AppDesignTokens` for spacing. New explanation copy belongs in `lib/core/strings/app_strings.dart`.

## Existing Quick Add category ranking

- `QuickAddCategorySuggester` ranks active categories using expense transactions in an inclusive 60-calendar-day window ending on the injected current day.
- Its score is 50% normalized frequency and 50% normalized recency. Recency adds `60 - ageInDays` for each transaction.
- Categories without history fall back to persisted plan order, followed by other categories in stored category order; ties among scored categories are deterministic by lowercase category name, then ID.
- `quickAddSuggestedCategoriesProvider` currently loads the persisted budget state and computes this ranking asynchronously. It is a general category ranking, not merchant-specific memory.

## Transaction note / merchant storage

- `MoneyTransaction` already has `title` and `note` string fields; both are part of the existing transaction JSON representation.
- Paste parsing places the extracted merchant into the editable note. `TransactionListNotifier.addTransaction` trims and stores the note, and uses the supplied title (the paste dialog supplies the note as title when non-empty).
- This feature can derive merchant/category associations from existing expense transaction notes, falling back to title when note is empty. No additional transaction field or persisted structure is needed.
- No merchant text should be logged or sent outside the device. The proposed index is transient in-memory data rebuilt from the current transaction/category lists.

## Category model and lifecycle

- `BudgetCategory` is an immutable value object with `id`, `name`, icon/color codes, and monthly limit. There is no category archive flag or separate lifecycle field in this entity.
- Therefore, “category still exists” must be determined by membership in the current active category list. Transactions whose category IDs are absent from that list must be ignored.
- Category names provide the human-readable suggestion/reason; IDs are the stable grouping key.

## Implementation implications

- Build a pure normalization/matching/index service over existing `MoneyTransaction` and active `BudgetCategory` inputs, with an injected clock.
- Expose it through a memoized Riverpod provider watching transaction and category list state, so the index is rebuilt when either source changes and not on each text-field rebuild.
- Keep the UI integration confined to the paste confirm screen. The existing Quick Add ranking remains the fallback when no merchant-specific suggestion exists.
- Do not persist the index or normalized merchant keys. No schema or dependency change is required.
