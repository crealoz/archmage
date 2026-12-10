---
processor: MagentoFrameworkPlugin
rules: magentoFrameworkPlugin
file_type: di
sponsors_fixer: no
---

# MagentoFrameworkPlugin

## When this fires
A plugin in `etc/di.xml` targets a class under `Magento\Framework\…`. Framework
classes are instantiated millions of times across all areas; intercepting them
applies your plugin to **every** consumer, with broad blast radius and
performance cost.

The finding is high, not medium, when the target is a base class extended by
many others: `AbstractModel`, `AbstractExtensibleModel`, `AbstractDb`,
`AbstractCollection`, `DataObject`, `AbstractBlock`, `Template`, `Action`.
A plugin on a base class is inherited: every subclass gets its own interceptor,
including classes that have no plugin of their own. Option A below is the fix
to prefer there.

## How to confirm
EasyAudit reports every `<type>` that has a `<plugin>` child and whose name
contains `Magento\Framework`. It does not read the plugin node.

1. Open the `di.xml` at the reported line. If the node is
   `<plugin name="…" disabled="true"/>`, it switches off a plugin declared
   elsewhere and adds no interception: false positive.
2. Otherwise open the plugin class and note which methods it intercepts
   (`before*`, `after*`, `around*`).
3. Search where the intercepted method is called. A method on the path of
   every request (`ActionInterface::execute`, `ResponseInterface::sendResponse`,
   a base class's `load` or `save`) is the case the rule is about. A method
   only called from a console command or an admin screen costs little at run
   time; the finding stands, but say that the impact is not measured.
4. On EasyAudit 2.1.0 and older, a finding on Magento's own `app/etc/di.xml`
   is a false positive (fixed in 2.2.0). Never edit that file.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, in order of preference:

### Option A — re-target a more specific subclass
If the plugin only cares about behaviour exposed by a subclass (e.g.
`Magento\Catalog\Model\Product` rather than `Magento\Framework\Model\AbstractModel`),
move the plugin's `<type name="…">` to that subclass.

### Option B — replace with a domain-specific extension point
- Event observer (if the framework class dispatches events for the operation
  you wanted to intercept)
- Custom interceptor on a domain class higher up the stack
- For repository plugins, target `Vendor\…\RepositoryInterface` not the
  framework save/load mechanism

### Option C — accept the plugin, document it
Some framework plugins are unavoidable (auth, logging, security). If yours is,
keep the plugin and **add a justification comment** in `di.xml`:
```xml
<!-- justification: framework-wide audit logging required for SOC2 compliance -->
<type name="Magento\Framework\App\ActionInterface">
  <plugin name="vendor_audit" type="Vendor\Module\Plugin\AuditLogger"/>
</type>
```

## Integrity check
- Re-run the check to confirm cleared (Options A and B only).
- On the target Magento install:
  ```
  bin/magento setup:di:compile
  ```
- Run integration tests across all areas (frontend, adminhtml, webapi).
  Framework plugins fire everywhere — regressions surface in unexpected places.
