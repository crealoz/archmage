---
processor: CountOnCollection
rules: countOnCollection, magento.performance.count-on-collection
file_type: php
mapped_to: countOnCollection
sponsors_fixer: yes
---

# CountOnCollection

## When this fires
`count($collection)` or `sizeof($collection)` called on a Magento collection.
This loads every row and instantiates a model object just to count them; the
collection's own `getSize()` runs a `SELECT COUNT(*)` instead.

## Fix by hand
Replace `count($collection)` or `sizeof($collection)` with
`$collection->getSize()`.

## Edge cases
- If the code needs the number of items *already loaded* (after filters applied
  in PHP, or after the collection was modified in memory), `getSize()` gives a
  different answer because it asks the database. Keep `count()` there and say so.
- If the same collection is iterated afterwards in the same function
  (`foreach ($collection as …)`, or `$collection->getItems()`), keep `count()`
  and say so. `count()` loads the collection and the loop reuses the loaded
  items; `getSize()` would add a `SELECT COUNT(*)` query and save nothing:

  ```php
  if ($collection->count()) {          // loads the collection
      foreach ($collection as $item) { // reuses what is loaded
      }
  }
  ```

  EasyAudit 2.1.0 and later no longer report this case. Older versions do, and
  the sponsors fixer then patches it: discard a generated patch that replaces
  `count()` on a collection iterated in the same function.
- Arrays and other non-collection values: the rule does not apply. Leave them.

## Check
Re-run the check.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.

Read each patch against the edge cases above before applying it. With an
EasyAudit older than 2.1.0, `count()` on a collection that is iterated in the
same function is still reported and patched: discard that patch.
