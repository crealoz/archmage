---
processor: SameModulePlugins
rules: sameModulePlugin
file_type: di
sponsors_fixer: no
---

# SameModulePlugins

## When this fires
A plugin's `<type name="X"/>` targets a class **inside the same module that
defines the plugin**. Plugins exist for cross-module extension; intercepting
your own class is just an indirection — inline the logic instead.

On EasyAudit 2.1.0 and older, Magento's own `app/etc/di.xml` is reported
(`ExecuteCommitCallbacks` on `Magento\Framework\DB\Adapter\AdapterInterface`):
false positive, fixed in 2.2.0. Never edit that file.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. Open the target class (the one being intercepted).
2. Inline the plugin's `before*` / `after*` / `around*` body into the relevant
   method directly:
   - `before*` → first lines of the method
   - `after*` → last lines of the method (operating on `$result`, returning it)
   - `around*` → wrap the original body (most invasive — usually a sign the
     interception was a workaround for something refactor-worthy)
3. Remove the `<plugin>` node from `di.xml`.
4. Delete the plugin class if it had no other consumers.

## Integrity check
- Re-run the check to confirm cleared.
- Unit-test the target class — its behaviour must be identical pre- and
  post-inline.
- On the target Magento install: `bin/magento setup:di:compile`.
