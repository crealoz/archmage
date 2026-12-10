---
processor: UnusedModules
rules: unusedModules
file_type: xml
sponsors_fixer: no
---

# UnusedModules

## When this fires
A module is present in the codebase but disabled in `app/etc/config.php`
(`'Vendor_Module' => 0`). Its code is dead weight: it is still read, searched
and maintained, and it falls out of step with the rest of the project.

## How to confirm
1. Open `app/etc/config.php` and find the module: the finding is real when
   its line reads `'Vendor_Module' => 0`.
2. Check that this `config.php` is the one deployed. Some projects enable
   modules per environment in their deployment pipeline: search the deploy
   scripts and CI configuration for `module:enable`.
3. Search for what still depends on the module: its name in the `<sequence>`
   of another `module.xml`, its package in a `composer.json` `require`. A
   dependency on a disabled module is a second problem to report.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). **This is a
high-blast-radius change** — modules can be referenced via composer scripts,
deploy automation, or downstream client code that the static scan cannot see.
**Confirm with the user before removing.**

### Step 1 — find out since when it is disabled
`git log -S"'Vendor_Module' => 0" -- app/etc/config.php` gives the commit that
disabled it.

### Step 2 — observe (don't delete yet)
The module must have been disabled for at least one full release cycle. Watch for:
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
