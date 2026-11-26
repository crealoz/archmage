---
processor: UnusedModules
rules: unusedModules
file_type: xml
sponsors_fixer: no
---

# UnusedModules

## When this fires
A module is registered + enabled but no other module references its classes,
DI configuration, events, or layout updates. It costs DI compilation time and
deploy time for no benefit.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). **This is a
high-blast-radius change** — modules can be referenced via composer scripts,
deploy automation, or downstream client code that the static scan cannot see.
**Confirm with the user before disabling.**

### Step 1 — disable in config
On the target Magento install:
```
bin/magento module:disable Vendor_Module
```
This sets `Vendor_Module => 0` in `app/etc/config.php`.

### Step 2 — observe (don't delete yet)
Leave the module disabled for at least one full release cycle. Watch for:
- 404s in the storefront / admin
- Errors in `var/log/exception.log`
- Failures in deployment pipelines

### Step 3 — remove (only after observation)
If the disabled module produced no fallout:
- Remove the directory under `app/code/Vendor/Module/` or unrequire from
  composer.
- Remove the entry from `app/etc/config.php`.
- Run `bin/magento setup:upgrade` and `bin/magento setup:di:compile`.

## Integrity check
- Re-run the check to confirm cleared (after step 3).
- Smoke-test the storefront and admin.
- Re-deploy in a staging environment.
