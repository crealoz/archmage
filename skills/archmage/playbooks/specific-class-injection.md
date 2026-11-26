---
processor: SpecificClassInjection
rules: collectionMustUseFactory, repositoryMustUseInterface, modelUseApiInterface, specificClassInjection, statefulModelInjection, resourceModelInjection
file_type: php
sponsors_fixer: partly
---

# SpecificClassInjection

## When this fires
Constructor injection of a class that should not be injected directly:
- A `Magento\…\Collection` (loads at injection time, single instance shared
  across requests) → `collectionMustUseFactory`
- A concrete `…Repository` instead of its `…RepositoryInterface` →
  `repositoryMustUseInterface`
- A concrete model instead of its API data interface → `modelUseApiInterface`
- A `Magento\…\ResourceModel` (internal layer; consumers should use the
  repository) → `resourceModelInjection`
- A stateful model that should be created per-use via factory →
  `statefulModelInjection` / `specificClassInjection`

## Fix by hand
| Rule | Change |
|---|---|
| `collectionMustUseFactory` | Replace the `...\Collection $coll` parameter with `...\CollectionFactory $collFactory`; replace each use with `$this->collFactory->create()`. |
| `repositoryMustUseInterface` | Retype `Vendor\...\FooRepository` to `Vendor\...\Api\FooRepositoryInterface`. |
| `modelUseApiInterface` | Retype the concrete model to its `...\Api\Data\...Interface`. |
| `specificClassInjection` / `statefulModelInjection` | Inject the model's `Factory`; call `->create()` where a fresh instance is needed. |
| `resourceModelInjection` / `noResourceModelInjection` | Use the repository (or a collection factory) instead of the resource model, and update the call sites. |

After switching to a factory, every place that used the property must call
`->create()`. Create the instance once per use, not once per loop iteration
unless a fresh object is really needed.

## Edge cases
- `readonly` classes and classes with no mutable state are safe to inject
  directly even when they extend a model base class. Leave them and say so.
- An interface type only works if a `preference` exists for it. Check `di.xml`
  before retyping.
- If the class is extended or used elsewhere, search for consumers before
  changing its constructor: `grep -rn "ClassName" <project> --include=*.php`.

## Check
`php -l`, re-run the check, run the unit tests.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
