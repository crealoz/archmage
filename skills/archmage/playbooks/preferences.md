---
processor: Preferences
rules: duplicatePreferences
file_type: di
sponsors_fixer: no
---

# Preferences

## When this fires
Two `<preference for="X" type="…"/>` nodes target the same interface/class —
either across multiple `di.xml` files (most common), or in the same file. The
last-loaded preference wins; the others are dead config.

## How to confirm
EasyAudit groups the `<preference for="X">` nodes by area (the folder of the
`di.xml`: `etc/`, `etc/frontend/`, `etc/adminhtml/`…) and reports two or more
in the same area. A global preference and an area one for the same interface
are not reported.

1. Open each `di.xml` listed in the finding and check both nodes are there and
   not commented out.
2. Check both modules are enabled in `app/etc/config.php`. A preference in a
   disabled module is never loaded: the duplicate does not exist at run time.
   Say so; the cleanup is to remove that module (see
   [`unused-modules.md`](unused-modules.md)).
3. Both loaded: the finding is real. The one that wins is in the module loaded
   last (`<sequence>` in `module.xml`, then the order of `config.php`).

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. Identify the conflicting `<preference>` nodes (the report metadata lists
   them).
2. Decide which should win:
   - **Most specific scope wins** — area-scoped (`etc/adminhtml/di.xml`)
     overrides global (`etc/di.xml`).
   - **Most recently maintained** — check `git log` on each file.
   - **Match the project's intent** — ask the user if both look intentional.
3. Remove the redundant `<preference>` node(s). Keep one.
4. If both are intentional with different `sortOrder` (rare), document the
   layering with a comment above each:
   ```xml
   <!-- layering: this preference applies in adminhtml, the global one in etc/di.xml applies elsewhere -->
   ```

## Integrity check
- Re-run the check to confirm cleared.
- On the target Magento install:
  ```
  bin/magento setup:di:compile
  ```
- Hit the affected page/feature; confirm the chosen implementation is in use
  (e.g. `var_dump` the resolved class temporarily, or use Xdebug).

## Why there is no automatic fix
Which declaration should win depends on module load order and on intent, and
the duplicates usually sit in different modules' `di.xml`. That is a decision,
not a mechanical edit.
