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
