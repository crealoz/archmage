---
processor: ProxyForHeavyClasses
rules: noProxyUsedForHeavyClasses
file_type: php
mapped_to: proxyConfiguration
sponsors_fixer: yes
---

# ProxyForHeavyClasses

## When this fires
A class injects a "heavy" dependency (Session, Collection, ResourceModel) in
its constructor without a `\Proxy`. Heavy deps loaded eagerly at every request
slow boot time across the whole area.

## Fix by hand
In the consumer module's `etc/di.xml`, pass a proxy for the heavy argument:

```xml
<type name="Vendor\Module\Model\Consumer">
    <arguments>
        <argument name="heavyDep" xsi:type="object">Vendor\Module\Model\Heavy\Proxy</argument>
    </arguments>
</type>
```

`name` is the constructor parameter name without `$`. The PHP constructor does
not change; Magento generates the `Proxy` class.

## Edge cases
- A `final` class cannot be proxied.
- If the dependency is an interface, proxy the concrete class behind it.
- If the consumer uses the dependency on every request (a block or view model
  that always renders), a proxy gains nothing. Leave it and say so.

## Check
Re-run the check. On a Magento install: `bin/magento setup:di:compile`.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
