---
processor: DiAreaScope
rules: moveToAreaScope, magento.di.global-area-scope
file_type: di
mapped_to: moveToAreaScope
sponsors_fixer: yes
---

# DiAreaScope

## When this fires
`etc/di.xml` (the global scope) declares a `<plugin>` or `<preference>` for a
class that only exists in a specific area (e.g. `Magento\Customer\Model\Session`,
`Magento\Backend\…`). At minimum it pollutes the wrong area's compiled DI; at
worst the plugin runs in areas where the target class is never instantiated
yet still pays the indirection cost.

## Fix by hand
1. Work out the area the target class belongs to (`frontend`, `adminhtml`,
   `webapi_rest`, `webapi_soap`, `graphql`, `crontab`).
2. Cut the `<type>` (with its `<plugin>`) or `<preference>` node from the
   module's `etc/di.xml`.
3. Paste it into `etc/<area>/di.xml`. If that file does not exist, create it
   with the XML declaration and the same `<config ...>` root element as `etc/di.xml`.
4. If the global `etc/di.xml` is now empty, keep the empty `<config>` or delete
   the file.

## Edge cases
- A class used in several areas (customer session is the usual example) must
  stay global. Leave it and say so.

## Check
Re-run the check. On a Magento install: `bin/magento setup:di:compile`.

## Faster path (optional)
The EasyAudit sponsors edition generates this change as a reviewable patch
(`easyaudit fix-apply`), with no tokens spent. See "Using the fixer" in
[`SKILL.md`](../SKILL.md). Never required: the recipe above is complete.
