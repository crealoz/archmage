---
processor: ProxyForHeavyClasses
rules: noProxyUsedForHeavyClasses
file_type: php
mapped_to: proxyConfiguration
sponsors_fixer: yes
---

# ProxyForHeavyClasses

## When this fires
A class injects a "heavy" dependency in its constructor without a `\Proxy`:
any `…Session` class, or a class from EasyAudit's heavy-class list. Heavy deps
loaded eagerly at every request slow boot time across the whole area.
Collections are not in scope here: they need a factory, not a proxy (see
[`specific-class-injection.md`](specific-class-injection.md)).

Not reported, because the class is only instantiated to run and always uses
its dependencies:
- controllers, including one that extends an intermediate class of the module
  (`Download extends AbstractController extends Action`);
- cron job classes, declared as `instance` of a `<job>` in a `crontab.xml`.
  Cron also runs under the CLI, where no PHP session is started.

Console commands are not exempt: see
[`no-proxy-in-commands.md`](no-proxy-in-commands.md).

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
- Leave an injection without a proxy only when you can show that the
  dependency is used on every instantiation of the class. Controllers and cron
  job classes are in that case, and EasyAudit does not report them.
- A block or a ViewModel is not in that case by default. It is created when the
  layout is generated, before any rendering: a block with a cache lifetime
  returns its stored HTML without running `_toHtml()`, a ViewModel is created
  as a layout argument whether or not the template uses it, and the dependency
  may only serve one method called under a condition. Without a measurement
  that proves the dependency is always used, declare the proxy: it is one line
  of `di.xml`. Do not call the finding "no impact" on the reading of the code
  alone.
- Being in the admin area is not such a case. `Magento\Backend\Model\Session`
  is already loaded by the admin action context, but a service that injects it
  can be instantiated elsewhere (cron, CLI, web API). Magento core declares
  `Magento\Backend\Model\Session\Proxy` for its own services; do the same.
- EasyAudit 2.0.0 does not see a proxy that is correctly declared
  (crealoz/easyaudit-cli#16). If the proxy is in `di.xml` with the right
  argument name, the finding is a false positive on that version.

## Where the cost is highest
The rule gives every finding the same severity. Two cases deserve to be
handled first, and said to the user:

- The class is referenced from the `default` layout handle (a block class or a
  ViewModel argument in `default.xml`): it is instantiated on every page.
  After 2.1.0 EasyAudit says so in the message ("instantiated on every page:
  handle this one first"). It only reads the `default.xml` files of the
  scanned path: on an older version, or for a handle merged into every page
  another way, look for the class in the layout files yourself.
- A getter calls `SessionFactory::create()` (or another heavy factory) each
  time it runs. If the template or the callers call that getter several times
  per page, keep the created object in a property.

## Check
Re-run the check. On a Magento install: `bin/magento setup:di:compile`.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
