---
processor: CollectionInLoop
rules: magento.performance.collection-in-loop, magento.performance.save-in-loop
file_type: php
sponsors_fixer: no
---

# CollectionInLoop

## When this fires
A collection or model is loaded inside a `foreach` / `for` / `while`:
- `$collection->load()` inside the loop body
- `$factory->create()->load($id)` inside the loop body
- `$repository->getById($id)` inside the loop body
- `$collection->getFirstItem()` inside the loop body

This is the **N+1 query problem** — every iteration hits the database. On
collections of 100+ items it's catastrophic.

## How to confirm
1. Find the call. With an EasyAudit older than 2.1.0 the reported line can be
   too early in a file with docblocks: search the enclosing method for
   `->load(`, `->getById(`, `->getFirstItem()` rather than trusting the line.
2. Check the call is in the loop body and runs on every iteration, not in the
   loop header (`foreach ($collection->load() as …)` loads once).
3. Check what it is called on. `getFirstItem()` or `load()` on a collection
   created **outside** the loop queries once and then answers from memory:
   false positive. On a collection or model created **inside** the loop
   (`$factory->create()…`), it is one query per iteration: real.
4. A repository `getById()` may keep an instance cache, which saves the repeat
   lookups of one id, not the first lookup of each. The finding stands.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, pick the right pattern:

### Pattern A — load all needed entities once, before the loop
```php
// Before
foreach ($orderIds as $id) {
    $order = $this->orderRepository->getById($id);
    // ...
}

// After
$searchCriteria = $this->searchCriteriaBuilder
    ->addFilter('entity_id', $orderIds, 'in')
    ->create();
$orders = $this->orderRepository->getList($searchCriteria)->getItems();
foreach ($orders as $order) {
    // ...
}
```

### Pattern B — build a map outside the loop, look up inside
When the loop iterates **other** entities and only needs data from a related
entity:
```php
// Before
foreach ($products as $product) {
    $stock = $this->stockRepository->get($product->getSku());
    // ...
}

// After
$skus = array_map(fn($p) => $p->getSku(), $products);
$stockBySku = [];
foreach ($this->stockRepository->getList(/* filter by SKU IN */)->getItems() as $stock) {
    $stockBySku[$stock->getSku()] = $stock;
}
foreach ($products as $product) {
    $stock = $stockBySku[$product->getSku()] ?? null;
    // ...
}
```

### Pattern C — hoist the collection
For `getFirstItem()` patterns where the loop key is the filter:
```php
// Before
foreach ($skus as $sku) {
    $product = $this->productCollectionFactory->create()
        ->addFieldToFilter('sku', $sku)
        ->getFirstItem();
}

// After
$collection = $this->productCollectionFactory->create()
    ->addFieldToFilter('sku', ['in' => $skus]);
$bySkU = [];
foreach ($collection as $product) { $bySku[$product->getSku()] = $product; }
foreach ($skus as $sku) {
    $product = $bySku[$sku] ?? null;
}
```

## Saves inside a storefront loop (`magento.performance.save-in-loop`)
Added to EasyAudit after 2.1.0. A `->save(` inside a loop, in a file under
`Controller/` that is not under `Adminhtml/`. Each iteration writes to the
database during a customer request; a save on a catalog entity also triggers
indexers, cache invalidation and observers every time.

Confirm before fixing:
- The rule matches the text `->save(`. Open the call: a `save()` on something
  that does not write to the database (a session, a cache, a file) is a false
  positive.
- Check how many iterations the loop can have. Once per cart line or per form
  row grows with the customer's data: real. A loop over a fixed, small list is
  real too, with a small cost: say so.

Fix, in order of preference:
1. Collect the changes in the loop and save once after it.
2. For many rows of one table, one `insertMultiple()` / `insertOnDuplicate()`
   or one `update()` with an `IN` condition on the resource model.
3. Move the work to a message queue consumer and answer the customer at once.

The rule only reads controllers. A save in a loop inside a class the
controller calls is not reported: when you fix a load in a loop there,
mention a save you see next to it.

## Integrity check
- Re-run the check to confirm cleared.
- Add a unit test asserting query count using Magento's `Query\Log` or the
  `\Magento\Framework\DB\Logger` profiler.
- Benchmark with a realistic dataset (100+ items) before and after — gains
  should be 10x+.
