---
processor: NoProxyInCommands
rules: noProxyUsedInCommands
file_type: di
mapped_to: proxyConfiguration
sponsors_fixer: yes
---

# NoProxyInCommands

## When this fires
A class registered as a CLI command (`Magento\Framework\Console\CommandList`)
injects a dependency without going through a `\Proxy`. Every registered
command is instantiated on each `bin/magento` call, so each constructor
dependency is built on every CLI invocation, whichever command runs.

Every constructor dependency is checked, one by one, except factories and the
optional `$name` parameter. Declaring a proxy for some of them does not clear
the others.

## Fix by hand
In the module's `etc/di.xml`, pass a proxy for each reported constructor
argument of the command class:

```xml
<type name="Vendor\Module\Console\Command\Foo">
    <arguments>
        <argument name="heavyDep" xsi:type="object">Vendor\Module\Model\Heavy\Proxy</argument>
    </arguments>
</type>
```

`name` is the constructor parameter name without `$`. Write the class name as
Magento does, without a leading backslash. The PHP constructor does not change;
Magento generates the `Proxy` class.

## Edge cases
- A `final` class cannot be proxied. Leave that argument and say so.
- If the type hint is an interface, proxy the concrete class that the
  preference resolves to, not the interface.

## Check
Re-run the check. On a Magento install: `bin/magento setup:di:compile`, then run
the command once.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
