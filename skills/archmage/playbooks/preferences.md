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
