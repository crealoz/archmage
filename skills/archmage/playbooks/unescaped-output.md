---
processor: UnescapedOutput
rules: magento.template.unescaped-output
file_type: phtml
sponsors_fixer: no
---

# UnescapedOutput

## When this fires
A `.phtml` template prints a value with `<?= … ?>` or `<?php echo … ?>` that
is neither escaped nor marked as safe. A value printed as is ends up in the
page as HTML: if it comes from a customer, an admin user, an import or an API,
it can carry script. This is the main source of cross-site scripting in
Magento templates. Added to EasyAudit after 2.1.0.

Not reported: `->escape*()` calls, methods whose name contains `Html`
(`getChildHtml()`, `toHtml()`), `$secureRenderer` output, `getJsLayout()`,
numeric casts, `count()`, plain literals, and anything marked `@noEscape` or
`@escapeNotVerified`.

The finding is high, except the translation of a plain literal
(`<?= __('Add to Cart') ?>`), which is low: its text comes from translation
files, not from user data.

## How to confirm
1. Read the expression in the message and find where its value comes from:
   open the block or ViewModel method it calls.
2. The method returns HTML it built or escaped itself: the output is safe, but
   EasyAudit cannot see it because the name does not contain `Html`. Mark it
   (see the workflow), do not escape it a second time.
3. The method returns stored or request data (a name, a label, a comment, a
   SKU, a URL, a config value an admin can edit): the finding is real.
4. An integer or a price formatted by PHP is not exploitable. The finding
   stands as a habit to keep; say so in one line, do not call it a
   vulnerability.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, escape for the place where the value is printed:

| Where the value is printed | Use |
|---|---|
| Text between tags | `$escaper->escapeHtml($value)` |
| Inside an attribute (`title="…"`, `data-x="…"`) | `$escaper->escapeHtmlAttr($value)` |
| A URL in `href` or `src` | `$escaper->escapeUrl($value)` |
| Inside a `<script>` or an inline handler | `$escaper->escapeJs($value)` |
| Inside a `style` value | `$escaper->escapeCss($value)` |

```php
<!-- Before -->
<span title="<?= $block->getLabel() ?>"><?= $block->getLabel() ?></span>

<!-- After -->
<span title="<?= $escaper->escapeHtmlAttr($block->getLabel()) ?>"><?= $escaper->escapeHtml($block->getLabel()) ?></span>
```

Use `$escaper`, not `$block->escapeHtml()`: see
[`deprecated-escaper-usage.md`](deprecated-escaper-usage.md). If the template
has no `/** @var \Magento\Framework\Escaper $escaper */` line, add it.

A translation with markup kept on purpose takes the allowed tags:
`$escaper->escapeHtml(__('Read the <a href="%1">terms</a>', $url), ['a'])`.

### When the value is already safe HTML
Say so in the template, where the next reader will look:

```php
<?= /* @noEscape */ $block->getRenderedTable() ?>
```

Only after step 2 of "How to confirm". Never add `@noEscape` to make a finding
disappear: it turns the check off for that line for good.

## Integrity check
- Re-run the check to confirm the finding cleared.
- `php -l` on the template.
- Render the page with a value containing `<b>"'&` and confirm it is shown as
  text. A value that now shows `&amp;lt;` was escaped twice: it was already
  escaped upstream.
