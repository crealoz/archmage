---
processor: AroundPlugins
rules: aroundToBeforePlugin, aroundToAfterPlugin, overrideNotPlugin, deepPluginStack
file_type: php
sponsors_fixer: yes
---

# AroundPlugins

## When this fires
The processor classifies an `around*` plugin as actually being a before- or
after-plugin (the `$proceed` invocation is at the very start or very end). A
before or after plugin does the same job with less overhead and a shallower call stack.

## Fix by hand
Decide which case you have by where `$proceed(...)` is called:

- **First statement, arguments possibly altered → `before` plugin.**
  1. Rename `around<Method>` to `before<Method>`.
  2. Drop the `callable $proceed` parameter.
  3. Return the (possibly modified) arguments as an array: `return [$arg1, $arg2];`
     or return nothing if they are unchanged.
- **Last statement, result possibly altered → `after` plugin.**
  1. Rename `around<Method>` to `after<Method>`.
  2. Drop `callable $proceed`; add `$result` right after `$subject`. Keep the
     original arguments after `$result` only if the body uses them.
  3. Return `$result` (modified or not).

No `di.xml` change is needed: the plugin class and its declaration stay the same.

## Other rules of this processor
- **`overrideNotPlugin`**: an `around*` method that has no callable parameter,
  or never calls it. It replaces the original method instead of wrapping it.
  If that is intended, say so and leave it; a `preference` states the same
  intent more clearly. If it is an oversight, call `$proceed(...)`.
- **`deepPluginStack`**: two or more around plugins target the same method.
  Each one wraps the next, so the cost and the difficulty of tracing the call
  add up. The finding lists the plugins and their `di.xml` declarations.
  Convert the ones that qualify to before or after plugins with the recipe
  above (they do not nest), or merge plugins of the same module into one.
  Plugins declared by other vendors are not yours to change: report them.

## Edge cases
- `$proceed()` wrapped in `try/catch`, called conditionally, or called more than
  once is a real around plugin. Leave it.
- A plugin that returns its own result on one branch without calling
  `$proceed()`, and calls it on the other, is a real around plugin too. A
  before plugin cannot skip the original method:

  ```php
  if ($quote->getData('custom_flag')) {
      return $this->buildOwnResult();   // $proceed is skipped
  }
  return $proceed($request);
  ```
- If `$proceed()` is never called, the plugin replaces the original method on
  purpose. Leave it and say so.

## Check
Re-run the check. Run the plugin's unit test if it has one.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.

Read each patch against the edge cases above before applying it. With an
EasyAudit older than 2.1.0, a plugin that skips `$proceed()` on one branch is
still reported and the fixer converts it, which breaks that branch: discard
that patch.
