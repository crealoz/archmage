---
processor: Helpers
rules: helpers
file_type: php
sponsors_fixer: no
---

# Helpers

## When this fires
Two anti-patterns under one rule:
1. **Helper class extending `\Magento\Framework\App\Helper\AbstractHelper`** —
   `AbstractHelper` is deprecated since 2.2; new code shouldn't use it.
2. **Helper called from `.phtml`** (`$block->helper('Vendor\Module\Helper\Data')`)
   — helpers in templates bypass the layout/ViewModel architecture.

## Where to start
Since 2.2.0 each finding ends with the size of the helper: "Size: N public
method(s), N constructor dependencies, referenced by N other scanned file(s)",
and the report lists the biggest and most referenced helpers first. Use it to
order the work, not to judge it:

- Many public methods and many references: a catch-all helper. Split it by
  subject into several services or ViewModels, one consumer at a time. Do not
  convert it in one change.
- Few references: the cheap ones to finish first.
- "Referenced by" counts the scanned files that contain the class name. A
  helper used from `vendor/`, or from layout XML and `di.xml`, is referenced
  more than the figure says: `grep -rn` the class name on the whole project
  before deleting anything.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

### For helpers consumed in templates
1. Identify what data the helper provides to the template (one or more
   methods).
2. Create `Vendor/Module/ViewModel/<Name>.php` implementing
   `\Magento\Framework\View\Element\Block\ArgumentInterface` with those
   methods (signatures preserved).
3. Declare the ViewModel in the layout XML for the consuming block:
   ```xml
   <arguments>
     <argument name="view_model" xsi:type="object">Vendor\Module\ViewModel\Name</argument>
   </arguments>
   ```
4. In the template, replace `$block->helper('…')->method()` with
   `$block->getData('view_model')->method()`.
5. If the helper is no longer used elsewhere, deprecate it (add
   `@deprecated` docblock) or delete it.

### For helper classes still in use elsewhere
If the helper provides genuinely cross-cutting utilities (used by 5+ PHP
classes, not just templates), the migration is heavier:
1. Identify the consumers via `grep -rn 'Vendor\\Module\\Helper\\Data'`.
2. Convert the helper to a regular service class (no `AbstractHelper`
   extension). It can keep the same FQCN initially.
3. Migrate consumers one at a time to inject the service directly.
4. Delete the `extends AbstractHelper` line and any `\Magento\Framework\App\Helper\Context`
   constructor parameter once consumers no longer use the inherited methods
   (`scopeConfig`, `urlBuilder`, etc.) — inject those services explicitly
   instead.

## Integrity check
- Re-run the check to confirm cleared.
- Unit-test the new ViewModel / service class.
- Render the affected templates / exercise the affected controllers.
