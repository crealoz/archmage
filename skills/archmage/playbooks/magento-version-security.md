---
processor: MagentoVersionSecurityCheck
rules: magento-version-security
file_type: composer
sponsors_fixer: no
---

# MagentoVersionSecurityCheck

## When this fires
The Magento version locked in `composer.lock` (`magento/product-community-edition`,
`product-enterprise-edition` or `magento2-base`) misses security patches of its
release line, or its release line is end-of-life, in extended support only, or
older than the newest one. One finding per missing patch, on line 1 of
`composer.lock`, naming the patch and its Adobe Security Bulletin (APSB).

This is a project-wide finding: no code change of yours causes it, and the hook
never reports it after an edit. It matters in an audit.

## How to confirm
EasyAudit reads the version from `composer.lock` and compares it with the
security data shipped with EasyAudit itself (`data/security/<release line>.json`).

1. Read the locked version: `grep -A2 '"name": "magento/product-' composer.lock`.
2. Compare with the Adobe security page:
   https://helpx.adobe.com/security/products/magento.html
3. An EasyAudit older than the latest bulletin does not know it: the list of
   missing patches can be short by the newest ones. Say which EasyAudit version
   you used.
4. "Could not be matched against the known security database" means a version
   EasyAudit has no data for (a new release line, or a custom version string).
   Not judged: check it by hand on the Adobe page.

Levels: a missing patch, an end-of-life or an extended-support line is `error`;
a fully patched line with a newer line available is `warning`.

## Workflow
Upgrading Magento is a human decision. Do not edit `composer.json` or run
`composer update` on your own.

1. Report the locked version, the missing patches with their APSB ids and
   their severity, and the target (`latest_patch` of the line, named in the
   message).
2. If the user asks for the upgrade: change the Magento constraint in
   `composer.json` to the target patch, run `composer update "magento/*" -W`
   on a branch, and say which commands they must run on their install
   (`bin/magento setup:upgrade`, `setup:di:compile`, static content deploy).
3. A move to a newer release line (2.4.7 to 2.4.8) is a project, not a patch:
   list it, do not start it.

## Integrity check
- `composer.lock` names the target version; re-run the scan: the patch findings
  are gone.
- `composer validate` passes; the project's own tests and a smoke test of
  checkout run on the upgraded branch.
