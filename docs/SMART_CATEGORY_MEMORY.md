# Smart Category Memory

Smart Category Memory is a transient, on-device suggestion index used only by the Paste-to-Parse confirmation screen.

## Source data and privacy

- The index is rebuilt from existing saved transactions and the current active category list.
- Only expenses assigned to categories that still exist are included. Income, unknown/deleted category IDs, and transactions outside the rolling 12-month calendar window are ignored.
- The merchant source is `note`, falling back to `title` when the note is empty.
- Normalized keys and aggregates exist only in RAM. They are never written to storage, logged, sent to a service, or added to transaction records.
- A category correction is learned from the corrected/saved transaction history on the next index build.

## Normalization

The same function is applied to historical notes and the parsed merchant:

1. Lowercase text.
2. Fold Arabic `أ/إ/آ → ا`, `ى → ي`, and `ة → ه`.
3. Strip Arabic diacritics and tatweel.
4. Normalize Arabic-Indic and Eastern Arabic digits, then remove digit runs.
5. Remove reference markers and their adjacent reference values (for example, `Ref: AB123456`, `RRN 987654`).
6. Replace punctuation with spaces.
7. Remove known leading processor/channel prefixes, trailing country-code tokens, and trailing ATM/terminal tokens.
8. Collapse whitespace.

Normalized notes shorter than three characters are ignored.

## Matching

- Exact normalized key match has precedence and uses only that key's history.
- Otherwise, compare the query and indexed key as token sets. Every token in the shorter string must occur in the longer string.
- Token matching is permitted only when the shorter string has at least two tokens or at least five characters. This deliberately prevents `cafe` from matching `cafe cairo airport kiosk`.
- Candidate categories are ordered by weighted match total, then lowercase category name, then category ID.

## Confidence and recency

The index uses integer weights:

| Transaction age | Weight |
|---|---:|
| 0–30 days | 3 |
| 31–90 days | 2 |
| 91 days through the 12-month boundary | 1 |

Named implementation constants are `recentWindowDays = 30`, `middleWindowDays = 90`, `recentWeight = 3`, `middleWeight = 2`, and `olderWeight = 1`.

- **Confident:** winning category has at least 2 matching transactions, at least 60% of total weighted matches, and strictly more weighted matches than the runner-up.
- **Tentative:** exactly one matching transaction exists across all matching history. It is shown first but is not preselected.
- **No suggestion:** no match, a tie, or conflicting history that does not meet the confident threshold. The top two candidates remain available on the result for diagnostics/future UI; the paste screen keeps the existing Quick Add category ranking.
- A 50/50 split returns no confident suggestion and exposes both candidates. A 70/30 split clears the 60% threshold and can be confident when the winner also has at least two matching transactions.

## Performance

The Riverpod `merchantCategoryMemoryIndexProvider` memoizes the asynchronous index. It awaits the resolved transaction/category list snapshots and rebuilds when either list or the injected clock changes. The builder processes at most 500 records per chunk and yields between chunks, keeping the event loop responsive during imports.

The unit suite includes a 50,000-transaction build sanity test with a generous 10-second upper bound. This is a regression guard, not a device-specific benchmark; production timing depends on browser/device hardware and note-text distribution.

## UI scope

Only the Paste-to-Parse confirmation screen consumes the memory. Confident suggestions are preselected with an explanation; tentative suggestions appear as the first unselected chip with softer wording. No suggestion preserves the current Quick Add ranking. Saving always remains an explicit user action.

Quick Add and the full transaction form are intentionally out of scope and remain follow-up work.
