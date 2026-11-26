---
processor: BrokenAcl
rules: brokenAcl
file_type: xml
sponsors_fixer: no
---

# BrokenAcl

## When this fires
An admin menu entry, controller, or system-config field references an ACL
resource id that does not exist in any `acl.xml` in the project. The admin UI
will silently hide the affected widget — users who *should* have access don't.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. **Identify the missing ACL id** from the report (e.g.
   `Vendor_Module::missing_resource`).
2. Decide: was the consumer wrong (typo), or is the ACL genuinely missing?
   - **Typo** → fix the reference in `etc/adminhtml/menu.xml` /
     `etc/acl.xml` consumer / controller `_isAllowed()` to match an existing
     resource id.
   - **Missing** → declare it under the appropriate parent in
     `Vendor/Module/etc/acl.xml`:
     ```xml
     <resource id="Vendor_Module::missing_resource" title="Manage X" sortOrder="100"/>
     ```
3. If the resource is admin-area only, place it under the standard
   `Magento_Backend::admin` tree.

## Integrity check
- Re-run the check to confirm the finding cleared.
- Run `bin/magento setup:upgrade && bin/magento setup:di:compile` on the target
  Magento install.
- Load the admin and confirm the menu/permission renders for an admin user
  with that role.
