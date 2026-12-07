# Savings Goals — Data Layer Inspection (Step 0)

**Inspected base:** `main` at `64afd664293548859296a0b3bc3d865d2884a2b2` (after PR #25 merge).  
**Scope:** schema/migration, backup/restore, transactions/categories, savings-rate calculation, and CSV export. This document was committed before implementation changes.

## 1. Storage schema v4 and migration behavior

Primary implementation: `lib/features/shared/data/data_sources/budget_storage_data_source.dart`.

- The single persisted payload is `mizan_budget_state_v1` (SharedPreferences; browser localStorage uses the `flutter.` prefix).
- Current schema is v4. `BudgetStoredState` contains categories, transactions, recurring rules, and settings.
- v1 converts decimal EGP amounts to integer piastres and snapshots the original v1 payload under `mizan_budget_state_v1_pre_v2_snapshot`.
- v2 validates and snapshots the migration input under `mizan_budget_state_v1_pre_v3_snapshot`, then adds initialized settings and advances to v3.
- v3 validates and snapshots the original raw payload under `mizan_budget_state_v1_pre_v4_snapshot`, adds an empty `recurringRules` list, writes v4, then returns the upgraded state.
- Existing future-schema protection refuses versions above the supported schema before rewriting the payload.
- Snapshot writes are checked; a failed snapshot aborts migration. Storage errors are wrapped as `StorageFailure`, preserving the original payload if the migration write has not happened.
- v4 validates recurring-rule IDs, category references, amounts, and transaction recurring metadata. Settings normalization fills `lastBackupExportedAt` and repairs unknown setup steps.
- Saves use a fresh SharedPreferences reload, refuse unknown future schemas, serialize the full state, validate it, and then write the payload.

## 2. Backup v4 export/import and restore confirmation

Primary implementation:
- `lib/features/backup/domain/entities/backup_data.dart`
- `lib/features/backup/domain/services/backup_parser.dart`
- `lib/features/backup/presentation/providers/backup_providers.dart`
- `lib/features/backup/presentation/dialogs/backup_dialog.dart`

Observed behavior:

- Backup format v4 exports categories, transactions, recurring rules, and settings.
- Parser accepts legacy versions v1, v2, v3, and current v4. v1 amounts are converted from legacy EGP values; v2+ amounts must be integer piastres.
- Import limits are 10 MiB and 50,000 total category + transaction + recurring-rule records. Transaction/category IDs and recurring-rule IDs are checked for uniqueness; expense and recurring expense category references are validated.
- v3/v4 require settings; v4 requires recurringRules. Older formats produce no recurring rules.
- Restore writes a normal undo snapshot immediately before applying imported state, rolls back to the previous in-memory state if restore persistence fails, and invalidates category/transaction/recurring providers after success.
- For legacy imports, the dialog first saves a separate pending confirmation snapshot, then asks for confirmation when current recurring rules will be lost. Cancel removes the pending snapshot; confirm proceeds to normal restore and its undo snapshot.
- The legacy warning currently reports only the number of recurring rules. The safety snapshot is persisted before the nested confirmation appears.

## 3. Transaction and category models

- `MoneyTransaction` stores amount as integer `amountMinorUnits`, with a compatibility EGP getter. It currently serializes optional recurring metadata only when present.
- Its copy method already supports clearing recurring metadata. Adding `goalId` requires carrying it through constructors, JSON, copy/equality/hash, and preserving null for existing records.
- `BudgetCategory` is a lightweight category record with id/name/icon/color/monthly limit; it does not store a spending/saving bucket.
- Bucket membership is represented in `settings.plan.buckets`: each bucket has `type` (`spending` or `saving`) and `categoryIds`.
- Therefore the saving category set must be derived from the current plan mapping, not from a field on the category model. Existing default seed categories are not inherently assigned a saving bucket.
- Category repository currently supports add/update/read; no category-delete operation exists in its interface. Category fallback behavior must be made robust for a category disappearing from the current category list/plan mapping, regardless of which future workflow causes that removal.

## 4. Analytics savings-rate behavior

Primary implementation: `lib/features/analytics/domain/calculations/analytics_calculator.dart` and `lib/features/analytics/presentation/providers/analytics_providers.dart`.

- Saving contributions are currently ordinary expense transactions whose category IDs belong to a `saving` plan bucket.
- The contribution sum is integer piastres and the contribution savings rate is contribution sum / income * 100.
- If there is no classified plan, the provider falls back to legacy net cash-flow savings rate (income minus all expenses).
- Goal contributions should remain ordinary expenses in saving categories, so existing analytics savings-rate behavior should include them without special-case goal arithmetic.

## 5. CSV export behavior

Primary implementation: `lib/features/transactions/domain/services/csv_exporter.dart`.

- Current columns are `date,type,amount_egp,category,note,recurring`.
- CSV output has a UTF-8 BOM and CRLF record separators.
- Text fields are formula-protected before CSV quoting. Existing protection is applied to category and note; goal names must receive the same protection.
- The goal column must be appended after recurring to preserve the existing column order.

## 6. Money limits and validation conventions

- `MoneyUnits.maximumSafeMinorUnits` is 9,007,199,254,740,991 piastres (the JavaScript-safe integer ceiling).
- Transaction and recurring-rule validation use this ceiling.
- Existing record import cap is 50,000 records and file-size cap is 10 MiB.
- Recurring date serialization uses strict date-only strings (`YYYY-MM-DD`) and date-only normalization helpers.

## 7. Implementation constraints carried forward

- Keep goals in the same single local state payload; do not introduce a second persistence system.
- Preserve v1-v4 backup compatibility and all existing settings/recurring data.
- Migration must snapshot the exact v4 raw string before writing v5, and must not write to the source key if validation or backup creation fails.
- Goal progress is derived from normal transactions with a matching `goalId`; there is no duplicated contribution ledger.
- Category bucket membership comes from the saved plan, and a goal with no currently available saving category must be represented as unable to receive new contributions rather than silently converting to spending.
- Keep the implementation data-only; no goal UI is in scope for this branch.
