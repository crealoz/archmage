---
processor: AdvancedBlockVsViewModel
rules: thisToBlock, advancedBlockVsVM, dataCrunchInPhtml
file_type: phtml
sponsors_fixer: partly
---

# AdvancedBlockVsViewModel

## When this fires
The processor inspects `.phtml` templates for two distinct anti-patterns:

1. **`thisToBlock`** — template uses `$this->` instead of `$block->`. `$this`
   refers to the block instance only because Magento sets it that way; the
   convention is `$block`.
2. **`advancedBlockVsVM`** / **`dataCrunchInPhtml`** — template performs heavy logic (loops with
   computation, repeated DB calls, conditionals stacked >3 deep) that should
   live in a ViewModel. Needs a design decision; no mechanical fix.

## Fix `thisToBlock` by hand
Replace `$this->` with `$block->` in the template, and add
`/** @var \Vendor\Module\Block\Name $block */` at the top if the file documents
its variables. The sponsors edition's fixer can also generate this change as a
patch (see "Using the fixer" in [`SKILL.md`](../SKILL.md)).

## Manual fix (`advancedBlockVsVM` / "Potential Data Crunch in Template")
Read the working method in [`SKILL.md`](../SKILL.md). Then per
template:

1. Identify the heavy logic (loops, computations, repeated `$block->get…()`).
2. Create `Vendor/Module/ViewModel/<DerivedName>.php`:
   ```php
   <?php
   declare(strict_types=1);
   namespace Vendor\Module\ViewModel;

   use Magento\Framework\View\Element\Block\ArgumentInterface;

   class DerivedName implements ArgumentInterface
   {
       public function methodMovedFromTemplate(): mixed
       {
           // ...moved logic...
       }
   }
   ```
3. Declare it in the layout XML for the block:
   ```xml
   <block …>
     <arguments>
       <argument name="view_model" xsi:type="object">Vendor\Module\ViewModel\DerivedName</argument>
     </arguments>
   </block>
   ```
4. In the template, replace inline logic:
   ```php
   <?php $viewModel = $block->getData('view_model'); ?>
   <?= $viewModel->methodMovedFromTemplate() ?>
   ```
5. Verify: unit-test the ViewModel methods (cheap — pure PHP), render the
   template, re-run the check to confirm the hit count dropped.

## Edge cases
- Getting the ViewModel itself is not data crunch: `$block->getViewModel()`,
  `$block->getData('view_model')`, or `getData()` with any key ending in
  `view_model` / `viewModel` (`attachment_view_model`). EasyAudit 2.0.0 only
  recognises the exact key `view_model`; a finding on a prefixed key is a
  false positive on that version.

## When there are very many of these
"Potential Data Crunch in Template" can produce thousands of findings on a
legacy project. Do not grind through them. Tell the user how many there are,
fix the templates on the pages that matter most, and agree on the rest.
