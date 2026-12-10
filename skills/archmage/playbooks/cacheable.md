---
processor: Cacheable
rules: useCacheable
file_type: xml
sponsors_fixer: no
---

# Cacheable

## When this fires
A layout XML block has `cacheable="false"`. This **disables Full Page Cache
for the entire page** that includes the block. The finding is high when the
layout handle is served to every visitor from Full Page Cache (`default`,
`catalog_*`, `catalogsearch_*`, `cms_*`) and low on other handles. Often added defensively without
a real per-request dynamic component.

## How to confirm

### Does the page use Full Page Cache at all?
EasyAudit grades the finding by the name of the layout handle only. Check what
the handle really is before spending time on it:

- **A private route** (customer account, a custom logged-in area) or **an AJAX
  handle**: these responses are not served from Full Page Cache, so
  `cacheable="false"` disables nothing there. Say so and leave it; do not add
  `getIdentities()` to a block that is never cached.
- **A handle merged into a public page**: search for
  `<update handle="<this_handle>"/>` in the layout files. If a public handle
  (`default`, a catalog or CMS page) includes it, the block disables the cache
  of that public page, whatever the severity says. Treat it as high.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, audit the block's PHP class:

### Step 1 — does the block have genuine per-request state?
Check the block class for:
- Constructor injection of `Magento\Customer\Model\Session`,
  `Magento\Checkout\Model\Session`, or `Magento\Customer\Model\Context`
- Calls to `$this->_request->getParam(...)` that affect rendered HTML
- Class hierarchy under `Magento\Customer\Block\`, `Magento\Checkout\Block\`,
  `Magento\Sales\Block\Order\`, `Magento\Wishlist\Block\` — these are
  **always** correctly `cacheable="false"`. Leave them.

### Step 2 — if yes, document and leave
Add a comment above the block declaration:
```xml
<!-- reason: renders per-customer order data; FPC must skip -->
<block class="Vendor\Module\Block\Order\Detail" cacheable="false" …/>
```

### Step 3 — if no, flip to `cacheable="true"` and add cache tags
Remove `cacheable="false"`. In the block class, implement `getIdentities()`
returning the entity tags that should invalidate this page:
```php
public function getIdentities(): array
{
    return [Product::CACHE_TAG . '_' . $this->getProduct()->getId()];
}
```

## Integrity check
- Re-run the check to confirm cleared (only for blocks you flipped to `true`).
- On the target Magento install:
  ```
  bin/magento cache:enable full_page
  bin/magento cache:flush
  ```
- Hit the page twice. Second hit should return `X-Magento-Cache-Debug: HIT`.
- Confirm customer-specific UI (logged-in nav, mini-cart, addresses) still
  renders correctly via Magento's private content / customer-data system.
