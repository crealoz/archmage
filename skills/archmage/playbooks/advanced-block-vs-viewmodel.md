---
processor: AdvancedBlockVsViewModel
rules: thisToBlock, advancedBlockVsVM, dataCrunchInPhtml
file_type: phtml
sponsors_fixer: partly
---

# AdvancedBlockVsViewModel

## When this fires
A `.phtml` template that gets no ViewModel calls `$block->get…()` or
`$block->is…()` to read data (`dataCrunchInPhtml`, one finding per call), or
calls `$this->get…()`, `is…`, `has…`, `can…` instead of `$block->` (`thisToBlock`,
one finding per template). Any data getter counts, not only heavy logic: the
data should come from a ViewModel. Moving it needs a design decision.

## How to confirm
`dataCrunchInPhtml` (EasyAudit `AdvancedBlockVsViewModel`):

1. The template gets a ViewModel (`$viewModel`, `$block->getViewModel()`, or
   `$block->getData('…view_model')` / `'…viewModel'`): EasyAudit skips the whole
   template. A finding in such a template is a false positive.
2. The call is not ignored by EasyAudit: `getJsLayout`, `getRenderer`,
   `getFormRenderer`, `getNameInLayout`, `getId`, `getHtmlId`, `getCssClass`,
   `getTemplate`, `getHelper`, `getButtonData`, any method containing `Child`,
   any method ending in `Url`, `Html`, `Pager` or `Toolbar`.
3. Otherwise the pattern is there: true positive, even for a one-line getter
   such as `$block->getFieldId('prefix')`. Heavy logic makes it worse, it is
   not the condition.

`thisToBlock`: the template contains `$this->get…(`, `is…(`, `has…(` or `can…(`.
`$this->escapeHtml()` is reported by `useEscaper`, not here.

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
- **A theme override of a core template** (a customer widget, a cart item
  renderer): the Block is Magento's and the getters are its API. Still a true
  positive, inherited from core; say so. A ViewModel means owning the whole
  template, so it is the user's decision, not a fix to make unasked.
- `$block->getFormKey()` is reported although it returns a security token, not
  business data (see [`known-false-positives.md`](../known-false-positives.md)).

## When there are very many of these
"Potential Data Crunch in Template" can produce thousands of findings on a
legacy project. Do not grind through them. Tell the user how many there are,
fix the templates on the pages that matter most, and agree on the rest.
