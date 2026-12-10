---
processor: OrphanedMview
rules: orphanedMview
file_type: xml
sponsors_fixer: no
---

# OrphanedMview

## When this fires
`mview.xml` declares `<view><subscriptions><table name="x" entity_column="y"/></subscriptions></view>`
where the table or column is not defined in any `db_schema.xml`. Mview will
either fail to attach the trigger or the trigger will reference a non-existent
column at runtime.

## How to confirm
EasyAudit looks for the table and the column in the `db_schema.xml` files of
the scanned path, and in a built-in list of Magento core tables.

1. Search every `db_schema.xml` of the project:
   `grep -rn 'name="<table>"' --include=db_schema.xml app vendor`.
2. Table declared by a module that was not scanned and that is not core:
   false positive of the scan scope.
3. Table created by a legacy setup script: search `Setup/` for
   `newTable(` or `getTable('<table>')`. The table exists in the database, so
   the trigger attaches; the finding is real as a migration to do (Option C),
   not as a broken subscription.
4. For a column finding, open the `<table>` node and compare `entity_column`
   with the `<column name="…">` entries, letter for letter.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. Determine which is missing — the table, the column, or both.
2. Decide: is the indexer / subscription **obsolete** or **incomplete**?

### Option A — drop the obsolete subscription
If the indexer no longer needs that table, remove the `<table>` node (or the
whole `<view>` if all subscriptions are dead). Re-run setup:upgrade.

### Option B — wire the subscription correctly
If the subscription is real but the schema is stale:
- Add the missing column or table to the appropriate
  `Vendor/Module/etc/db_schema.xml`.
- Run `bin/magento setup:db-declaration:generate-whitelist --module-name=Vendor_Module`
  to update `db_schema_whitelist.json`.

### Option C — migrate from a setup script
If the table was created by a legacy `InstallSchema` / `UpgradeSchema` script
(pre-2.3), move its declaration into `db_schema.xml` and delete the script.

## Integrity check
- Re-run the check to confirm cleared.
- On the target Magento install:
  ```
  bin/magento setup:upgrade
  bin/magento indexer:reindex <indexer-id>
  ```
- Confirm the indexer status is `valid` afterwards (`bin/magento indexer:status`).
