---
processor: SpecificClassInjection
rules: collectionMustUseFactory, repositoryMustUseInterface, modelUseApiInterface, specificClassInjection, statefulModelInjection, statefulBuilderInjection, resourceModelInjection, noResourceModelInjection, blockInjection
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
- A model extending `AbstractModel`, which holds state and should be created
  per-use via factory → `statefulModelInjection`
- A stateful framework builder (`FilterBuilder`, `FilterGroupBuilder`,
  `SortOrderBuilder`) instead of its factory → `statefulBuilderInjection`
- Any other concrete class → `specificClassInjection`. When the injected class
  is part of the scanned code, the finding is graded by its `implements`
  clause:
  - it implements a service interface: reported, and the message names the
    interface to inject;
  - it declares no interface: reported as low. There is nothing else to inject;
  - it implements only a marker or generic interface (`ArgumentInterface`,
    `OptionSourceInterface`, `Option\ArrayInterface`): not reported. ViewModels
    and option sources are injected as concrete classes.
- A Block class (`…\Block\…`) injected into a controller, a UI component,
  another block or any other class → `blockInjection`. A Block belongs to the
  layout and carries rendering state; injected through DI it is created
  outside the layout and used as a helper.

## Fix by hand
| Rule | Change |
|---|---|
| `collectionMustUseFactory` | Replace the `...\Collection $coll` parameter with `...\CollectionFactory $collFactory`; replace each use with `$this->collFactory->create()`. |
| `repositoryMustUseInterface` | Retype `Vendor\...\FooRepository` to `Vendor\...\Api\FooRepositoryInterface`. For a repository under `Model\ResourceModel` (e.g. `Magento\Customer\Model\ResourceModel\CustomerRepository`), the interface is directly under `Api\`: `Magento\Customer\Api\CustomerRepositoryInterface`. |
| `modelUseApiInterface` | Retype the concrete model to its `...\Api\Data\...Interface`. |
| `statefulModelInjection` | Inject the model's `Factory`; call `->create()` where a fresh instance is needed. |
| `statefulBuilderInjection` | Inject `FooBuilderFactory` and call `$this->fooBuilderFactory->create()` at the start of each method that builds a filter, a filter group or a sort order. |
| `specificClassInjection` | If the message names an interface, retype the argument to it. If the class declares no interface, leave the injection unless the class needs to be substituted; then extract an interface and add a `preference`. |
| `blockInjection` | Move the methods the consumer calls on the Block to a ViewModel (or a plain service class) and inject that in both places. To render a block from PHP, create it through the layout: `$layout->createBlock(Foo::class)`. |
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

## Classes outside the scanned code
EasyAudit grades `specificClassInjection` only when the injected class is part
of the scanned code. For a core or third-party class (the message then says
"manual verification recommended"), it cannot know whether an interface
exists. You can: open the class under `vendor/` and read its declaration.

1. It implements a service interface (`Magento\Backend\Model\Url` →
   `Magento\Backend\Model\UrlInterface`, `Magento\Directory\Model\PriceCurrency`
   → `Magento\Framework\Pricing\PriceCurrencyInterface`): check that a
   `preference` maps the interface to the class
   (`grep -rn "for=\"<Interface>\"" vendor/magento/*/etc --include=di.xml`),
   then retype the argument to the interface.
2. It has no interface, or only a marker one (`ArgumentInterface`,
   `OptionSourceInterface`): leave the injection and say there is nothing else
   to inject. This is a false positive, not debt.
3. `vendor/` is not available: say you could not check, and do not retype.

Never add an interface or a `preference` for a class you do not own.

## Check
`php -l`, re-run the check, run the unit tests.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
