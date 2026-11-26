---
processor: UseOfRegistry
rules: use_of_registry
file_type: php
sponsors_fixer: no
---

# UseOfRegistry

## When this fires
Code uses `\Magento\Framework\Registry::registry('key')` or
`Registry::register(...)` — either as a constructor injection or via static
calls. `Registry` is **deprecated since 2.3** and is a request-scoped global
state side-channel that breaks DI and testability.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). The right
replacement depends on the read/write topology:

### Pattern A — same class registers and reads (self-registered)
Trivial: replace with a private property.
```php
// Before
public function setCurrent(Product $p): void {
    $this->registry->register('current_product', $p);
}
public function getCurrent(): Product {
    return $this->registry->registry('current_product');
}

// After
private ?Product $currentProduct = null;
public function setCurrent(Product $p): void { $this->currentProduct = $p; }
public function getCurrent(): ?Product { return $this->currentProduct; }
```
Drop `Registry` from the constructor. Delete the old setter call sites if the
property is now set in the constructor.

### Pattern B — controller registers, blocks read (most common)
Migrate the consumer block to a **ViewModel** that takes the entity via the
layout `<arguments>`:
1. Stop registering in the controller. Instead, set the entity on the layout
   block via `$block->setData('product', $product)` in `execute()` — or
   convert the controller→block flow to a `Result\Page` and set on the
   ViewModel.
2. Convert the consumer block to use a ViewModel injected via layout XML
   `<arguments><argument name="view_model" xsi:type="object">…</argument></arguments>`.
3. Remove the `Registry` injection from the consumer.

### Pattern C — cross-module side-channel (rare, hard)
Some legacy code uses Registry as a publish-subscribe bus across plugins
(`unregister` then `register` to "publish" mid-request). There's no clean
replacement — discuss with the user. Options: dispatch an event, inject a
shared `\Magento\Framework\DataObject` value object as a service, or accept
the Registry usage and document why.

## Integrity check
- Re-run the check to confirm cleared.
- Unit-test every consumer of the formerly-Registry'd value.
- For controller→block flows: load the page in a browser and confirm the
  entity renders.
