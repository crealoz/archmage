---
processor: DeprecatedEscaperUsage
rules: useEscaper
file_type: phtml
sponsors_fixer: yes
---

# DeprecatedEscaperUsage

## When this fires
A `.phtml` template calls `$block->escapeHtml(...)` or `$this->escapeHtml(...)`.
These methods are deprecated on `AbstractBlock` since Magento 2.2; the
template-scope `$escaper` should be used instead.

## Fix by hand
Replace `$block->escapeX(...)` and `$this->escapeX(...)` with
`$escaper->escapeX(...)`, for `escapeHtml`, `escapeUrl`, `escapeJs`,
`escapeHtmlAttr`, `escapeQuote`, `escapeJsQuote` and `escapeXssInUrl`. It is a
rename: arguments and behaviour are unchanged.

Add `/** @var \Magento\Framework\Escaper $escaper */` at the top of the template
if the file documents its variables.

## Edge cases
- Magento provides `$escaper` when it renders a template. A template rendered
  through a custom mechanism may not have it; in that case leave the call and say so.

## Check
Re-run the check and render the page once.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
