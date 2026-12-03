# Mizan storage schema v2: recovery and rollback

## Stored format

- SharedPreferences key: mizan_budget_state_v1 (unchanged).
- Schema version: schemaVersion: 2.
- Transaction amount and category monthlyLimit values are integer piastres.
- Legacy payloads without schemaVersion are interpreted as v1 EGP doubles.
- Before the first successful v1 migration, the exact original JSON string is retained at SharedPreferences key mizan_budget_state_v1_pre_v2_snapshot.

On Flutter Web, SharedPreferences prefixes localStorage keys with flutter. The corresponding browser keys are flutter.mizan_budget_state_v1 and flutter.mizan_budget_state_v1_pre_v2_snapshot.

## Recovery snapshot

The snapshot is written only if it does not already exist, and it is saved before the migrated payload replaces the original storage value. Migration validation occurs before either write. If snapshot persistence fails, migration stops and the original payload remains in place.

The snapshot is a copy of the data at the moment of migration. It does not include transactions or category changes made after migration.

## Rollback risk

Do not simply deploy the old v1 application against a v2 payload. The old application interprets integer piastres as whole EGP values (for example, 1999 would be displayed as EGP 1,999 instead of EGP 19.99).

If rollback is required after users have continued working in v2:

1. Export a fresh v2 backup first. This contains all post-migration changes.
2. Do not overwrite the recovery snapshot.
3. Convert the v2 backup back to the v1 EGP-double format before restoring it into the old application. The migration snapshot alone only restores the pre-upgrade baseline and would discard post-upgrade changes.
4. Deploy the old application only after the v1-compatible data has been restored.

For emergency recovery of the original pre-migration baseline only, browser localStorage values are JSON-encoded strings. In the browser console, copy the snapshot string back to the primary key with:

    const snapshot = JSON.parse(
      localStorage.getItem('flutter.mizan_budget_state_v1_pre_v2_snapshot')
    );
    localStorage.setItem('flutter.mizan_budget_state_v1', JSON.stringify(snapshot));

Perform that operation only after stopping the v2 app and intentionally accepting restoration to the pre-migration baseline. Reload the v1 app afterward.

## Multi-tab limitation

Each repository mutation reloads SharedPreferences before reading and merging. A browser storage event from another tab invalidates transaction and category Riverpod state. This avoids ordinary stale-cache overwrites, but does not provide an atomic compare-and-swap. The manual two-tab checklist includes simultaneous writes; if that test demonstrates lost updates, a stronger coordination mechanism will be required.


## Schema v3 → v4 migration

Schema v4 adds the `recurringRules` array and recurring metadata on auto-posted transactions while retaining the existing primary SharedPreferences key. Before the primary payload is changed, the loader writes the exact original JSON string to `mizan_budget_state_v1_pre_v4_snapshot` (browser localStorage key: `flutter.mizan_budget_state_v1_pre_v4_snapshot`). Existing snapshots are never overwritten. If the snapshot cannot be written, migration stops and the primary payload remains unchanged.

The v3 → v4 conversion preserves categories, transactions, and settings, and initializes `recurringRules` to an empty list. A failed validation or primary write leaves the pre-migration primary payload intact. The migration is idempotent: once schemaVersion is 4, subsequent loads do not run it again.
