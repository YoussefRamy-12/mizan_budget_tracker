# Savings Goals and Sinking Funds — Data Layer (Part 1)

This document describes the data-layer contract introduced for goals. A sinking fund is represented by the same `Goal` entity with a non-null `targetDate`; there is no second entity or contribution ledger.

## Persistence and migration

- Local state is stored in the existing SharedPreferences payload.
- Schema v5 adds `goals` (empty by default) and nullable `goalId` on transactions.
- v4 migration validates the existing payload, writes its exact raw string to `mizan_budget_state_v1_pre_v5_snapshot`, then adds `goalId: null` to every transaction and `goals: []`, validates v5, and writes the upgraded payload.
- The pre-v5 snapshot is only written if absent, so retrying a failed migration does not replace the original recovery payload.
- A failed snapshot or payload write surfaces as `StorageFailure`; the source payload is not deliberately rewritten on failure. Corrupt payloads and unknown future schemas are refused without migration writes.
- Earlier schema migrations continue through v4 and then v5. Existing pre-v2, pre-v3, and pre-v4 snapshots remain unchanged.

## Goal entity

Fields: `id`, `name`, `targetPiastres`, nullable date-only `targetDate`, `categoryId`, date-only `createdAt`, and `isArchived`.

Validation:
- Name is non-empty after trimming and at most 40 Dart string code units.
- Target is a positive integer no greater than `MoneyUnits.maximumSafeMinorUnits`.
- ID and category ID are non-empty.
- Date-only target cannot precede date-only creation date.
- Dates serialize as `YYYY-MM-DD`.

## Contributions and category resolution

- A contribution is a normal expense transaction with `goalId`; progress is recomputed from the sum of all transactions linked to that goal.
- The transaction category is selected from saving buckets in `settings.plan.buckets`.
- The default category is the first currently available category in saving-bucket order, then categoryIds order.
- Creating a goal or contribution requires a currently available saving category. If the goal's stored category is no longer in a saving bucket, the repository and progress provider resolve it to the first available saving category.
- If no saving category is available, the progress result has `resolvedCategoryId == null` and `canReceiveContributions == false`; attempting a contribution throws a StateError.
- Goal import preserves a non-empty categoryId even if that category is no longer present/classified as saving. This permits fallback after category deletion; imported goal category IDs are not required to be in the category list.
- Goal-linked transactions must be expenses and must reference an existing goal. Legacy backup versions always import `goalId == null`.
- Deleting a goal removes the goal and clears goalId on its transactions; transaction rows and all other fields remain. Archiving only changes `isArchived`.

## Calculator semantics

All money calculations use integer piastres; the clock is injected.

- `savedPiastres`: sum of amounts for all transactions with this goalId.
- `remainingPiastres`: max(target - saved, 0).
- `progressFraction`: saved / target clamped to [0, 1]; raw saved amount is retained separately.
- `isCompleted`: saved >= target.
- `contributedThisMonth`: linked transaction sum for the injected clock's current calendar month.
- `monthsLeft`: target-month minus current-month, inclusive of the current month. Future dates are clamped to at least 1; past target months may yield zero or a negative month difference.
- `suggestedMonthlyPiastres`: integer ceiling of remaining / monthsLeft when monthsLeft is positive; null for a past target month with non-positive month difference.
- Status precedence: completed; noDate; overdue (target date before today); otherwise onTrack if saved meets the linear elapsed-date expectation from createdAt through targetDate OR this month's contribution meets the suggested monthly amount; otherwise behind.
- Linear expected amount uses an inclusive day count and BigInt intermediate arithmetic to avoid overflow at the supported money ceiling.

## Backup v5 and CSV

- Backup v5 contains goals and transaction goalIds. Parser validates goal IDs for uniqueness, goal references, goal target/name/date constraints, and counts goals in the shared 50,000-record limit.
- Backup v1-v4 remain supported and import with no goals and null goalIds.
- Legacy restore saves the existing full v5 state to the pending safety snapshot before confirmation and reports the number of existing recurring rules and goals that will not survive the imported backup (computed by comparing IDs).
- CSV keeps the existing columns in order and appends `goal` after `recurring`. The goal name is formula-protected and CSV-escaped like note text. BOM and CRLF behavior is unchanged.

## Explicit assumptions and limitations

1. Saving category order is derived from the persisted plan's bucket order and each saving bucket's categoryIds order; category list order does not override the plan mapping.
2. Goal IDs are unique within the goals collection. Transaction IDs remain independently unique.
3. Imported goals may retain an orphaned categoryId to support deleted-category fallback; new goal creation and contribution creation require a valid current saving category.
4. A transaction with goalId must be an expense. Category bucket membership is not frozen on historical transactions; if a goal category changes or disappears, the goal's effective category is resolved at read/contribution time.
5. The existing category repository currently has no delete operation. Fallback is implemented against the current category list and plan mapping, and is covered by tests that simulate category removal.
6. Active goal providers omit archived goals; the all-goals progress provider retains them.
7. Part 1 intentionally adds no goal screens, controls, localization, or presentation components. UI work belongs to Part 2.
8. No new dependencies, network calls, logs, or separate persistence stores are introduced.
