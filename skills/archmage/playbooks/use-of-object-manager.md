---
processor: UseOfObjectManager
rules: replaceObjectManager, magento.code.useless-object-manager-import
file_type: php
cost: 3
sponsors_fixer: yes
---

# UseOfObjectManager

## When this fires
Code calls `\Magento\Framework\App\ObjectManager::getInstance()->get(X)` or
`->create(X)`. ObjectManager bypasses the DI container and breaks testability.

## Fix by hand
1. Add the class to the constructor as a typed parameter and store it on a
   private property (constructor promotion is fine on PHP 8).
2. Replace `ObjectManager::getInstance()->get(X::class)` with `$this->x`.
3. For `->create(X::class)`, inject `XFactory` instead and replace the call with
   `$this->xFactory->create()`. Magento generates the factory class.
4. Remove the `ObjectManager` import if nothing else uses it.

## Unused import (`magento.code.useless-object-manager-import`)
The file has `use Magento\Framework\App\ObjectManager;` but never uses it,
usually because an earlier call was removed. Delete the `use` line. Nothing
else changes.

## Edge cases
- **Subclasses break when a constructor changes.** Before editing a non-`final`
  class, look for subclasses: `grep -rn "extends <ClassName>" <project> --include=*.php`.
  If there are any, update their constructors in the same change, or stop and
  ask. Treat a class marked `@api` as a public contract.
- **Line 1**: on EasyAudit 2.1.0 and older, a call written over two lines
  (`getInstance()` then `->get(X::class)` on the next line) is reported on
  line 1 of the file. The finding is right; search the file for `getInstance`.
- **Static methods** have no constructor: pass the dependency as an argument, or
  make the method non-static.
- **Circular dependencies**: inject a `\Proxy` (see
  [`proxy-for-heavy-classes.md`](proxy-for-heavy-classes.md)) or rethink the split.
- Factories, proxies and generated code legitimately use ObjectManager. Leave them.
- **Constructor fallback**: `$this->x = $x ?? ObjectManager::getInstance()->get(X::class);`
  looks like dead code kept for backward compatibility. It is live whenever a
  subclass overrides the constructor and calls `parent::__construct()` without
  passing `$x`. Before removing it, list the subclasses
  (`grep -rn "extends <ClassName>" <project> --include=*.php`) and read each
  `parent::__construct(...)` call. If some do not pass the argument, fix those
  subclasses in the same change, then remove the fallback. Say how many
  subclasses relied on it.

  Since 2.2.0 EasyAudit does the first pass and says it in the message:
  "This fallback is live: N of M subclass(es) … do not pass $x" or "No
  subclass in the scanned code relies on this fallback: it is dead code
  there". Its limits: direct subclasses only, positional arguments only, and
  only classes in the scanned path. So "dead code" is not a proof when the
  class is extended in `vendor/`, by a grandchild, or with named arguments:
  run the `grep` above on the whole project before removing the fallback.

## Check
`php -l` on the file, re-run the check, and run the unit tests: this edit
rewrites constructors and is the one most likely to break something.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
