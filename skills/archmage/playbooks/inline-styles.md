---
processor: InlineStyles
rules: inline_styles, magento.template.inline-style-attribute
file_type: phtml, html
mapped_to: extractInlineStyles
sponsors_fixer: yes
---

# InlineStyles

## When this fires
A `.phtml` template, or a Knockout `.html` template (`web/template/`), uses
`style="..."` on an element, or contains a `<style>` block. Both violate Content
Security Policy (CSP) and harm maintainability. Email and PDF templates are not
checked.

## Fix by hand
1. Move each `style="..."` value into a class in the module's stylesheet
   (`view/<area>/web/css/source/_module.less`, or the theme's equivalent) and
   put that class on the element. Reuse an existing class when one fits.
2. Move a static `<style>` block's rules into the same stylesheet and delete the block.
3. For a value that is computed in PHP, keep the computed value out of CSS text:
   set it as a `data-` attribute or a CSS custom property and let the stylesheet
   use it.

## Edge cases
- `<style>` containing PHP interpolation cannot be moved as is: apply step 3.
- Email and PDF templates often need inline styles. If the template is one of
  those, leave it and say so.

## Check
Re-run the check. On a Magento install: `bin/magento setup:static-content:deploy -f`,
load the page, confirm the look is unchanged and the console shows no CSP warning.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
