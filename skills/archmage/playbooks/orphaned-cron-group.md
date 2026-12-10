---
processor: OrphanedCronGroup
rules: orphanedCronGroup
file_type: xml
sponsors_fixer: no
---

# OrphanedCronGroup

## When this fires
A `<job>` in `crontab.xml` declares `group="vendor_custom"` but no
`cron_groups.xml` defines that group. The job will be filed under no schedule
and never run.

## How to confirm
EasyAudit knows the groups `default` and `index`, and the ones declared in a
`cron_groups.xml` **of the scanned path**.

1. Search every `cron_groups.xml` of the project:
   `grep -rn '<group id="<group>"' --include=cron_groups.xml app vendor`.
2. Declared by a module that was not scanned (for example `consumers`, from
   `Magento_MessageQueue`): false positive of the scan scope.
3. Declared nowhere: the finding is real. Check the spelling against the groups
   that do exist before creating a new one.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, pick one of:

### Option A — declare the group
Create or edit `Vendor/Module/etc/cron_groups.xml`:
```xml
<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
        xsi:noNamespaceSchemaLocation="urn:magento:module:Magento_Cron:etc/cron_groups.xsd">
  <group id="vendor_custom">
    <schedule_generate_every>15</schedule_generate_every>
    <schedule_ahead_for>20</schedule_ahead_for>
    <schedule_lifetime>15</schedule_lifetime>
    <history_cleanup_every>10</history_cleanup_every>
    <history_success_lifetime>60</history_success_lifetime>
    <history_failure_lifetime>600</history_failure_lifetime>
    <use_separate_process>1</use_separate_process>
  </group>
</config>
```

### Option B — move the job to an existing group
In `crontab.xml`, change `group="vendor_custom"` to `group="default"` (the
safe fallback) or another existing group.

## Integrity check
- Re-run the check to confirm cleared.
- On the target Magento install:
  ```
  bin/magento cron:install
  bin/magento setup:di:compile
  ```
- After 5 minutes, query `cron_schedule` for new entries with the job id.
