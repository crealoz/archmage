---
processor: IndexerCircular
rules: indexerCircular
file_type: xml
sponsors_fixer: no
---

# IndexerCircular

## When this fires
Two or more `indexer.xml` files declare a dependency cycle:
- A's `<dependencies>` references B
- B's `<dependencies>` references A (directly or transitively)

Magento will not be able to determine a deterministic reindex order.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). There is **no
mechanical fix** — discuss with the user before changing anything. Three
strategies, in order of preference:

1. **Drop the spurious dependency.** Often one direction was added defensively
   ("just in case A's data is needed"). Remove the unused `<indexer
   referenceId="A"/>` from B's `<dependencies>`.
2. **Merge the indexers.** If A and B always reindex together, they are one
   logical indexer. Combine their action classes into one and remove the
   duplicate `indexer.xml` entry.
3. **Extract a third indexer.** If A and B share a piece of data they both
   compute, move that computation into C and have both A and B depend on C
   (no longer on each other).

## Integrity check
- Re-run the check to confirm cleared.
- On the target Magento install:
  ```
  bin/magento indexer:reindex
  bin/magento indexer:status
  ```
  All indexers must reach `valid`. Run twice to confirm reindex order is
  deterministic (no flapping).
