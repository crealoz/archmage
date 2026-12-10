---
processor: CollectionInLoop
rules: magento.performance.collection-in-loop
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

## Also look for: saves inside a storefront loop
No rule reports this, but it sits next to the pattern above. In a frontend
controller or a class it calls, a repository or model `save()` on a catalog
entity inside a loop (once per cart line, per product, per row of a form)
writes to the database, triggers indexers and cache invalidation on every
iteration, during a customer request. If you see it while fixing a load in a
loop, mention it: collect the changes and save once after the loop, or move
the work to a queue consumer.

## Integrity check
- Re-run the check to confirm cleared.
- Add a unit test asserting query count using Magento's `Query\Log` or the
  `\Magento\Framework\DB\Logger` profiler.
- Benchmark with a realistic dataset (100+ items) before and after — gains
  should be 10x+.
