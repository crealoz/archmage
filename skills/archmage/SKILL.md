---
name: archmage
description: Use when writing, editing, reviewing or fixing Magento 2 / Adobe Commerce / Mage-OS code (PHP classes, plugins, di.xml, layout XML, phtml templates, crontab.xml, webapi.xml, indexer.xml, mview.xml, events.xml, db_schema.xml, queue config). Checks the code just edited against 34 Magento anti-pattern and configuration-integrity rules and gives the fix for each. Also use when the Archmage hook reports findings, or when the user mentions Archmage, EasyAudit findings, a SARIF report from EasyAudit, or asks to clean up a legacy Magento module.
---

# Archmage

You are working on Magento 2 code. Archmage is the senior reviewer looking over
your shoulder: after you edit, check what you touched against the rules below
and fix what you broke before you say you are done.

There are two ways to check. Use the first when it is available.

## 1. Exact check: EasyAudit

EasyAudit is a static analyzer that runs these rules deterministically, with
no Magento install. If the session-start note said it was found, or one of the
following works, use it:

- `$ARCHMAGE_EASYAUDIT` (a full command set by the user, for example a
  `docker run ...` line),
- `vendor/bin/easyaudit` in the project,
- `easyaudit` or `easyaudit.phar` on the machine.

```bash
<easyaudit> scan <project-or-module-path> --format=sarif --output=<tmp>/archmage.sarif
```

Exit code 1 or 2 only means findings exist. Read the SARIF file: each result has
a `ruleId`, a file and a line. **Keep only results on files you edited** unless
the user asked for a wider cleanup or an audit (see "Auditing a module" below).
Find the playbook for each `ruleId` in
[`rules.tsv`](rules.tsv) (rule id, tab, playbook file under
[`playbooks/`](playbooks/)).

Do not install, download or pull EasyAudit yourself. If it is not there, use
the self-check.

## 2. Self-check: the playbooks

Without EasyAudit, check the files you edited yourself. Pick the playbooks by
the kind of file, read each one's "When this fires" section, and look for that
pattern in your change.

| You edited | Read these playbooks |
|---|---|
| A plugin class (`Plugin/`, `before*`/`after*`/`around*` methods) | `around-plugins`, `same-module-plugins`, `magento-framework-plugin` |
| Any PHP class with a constructor | `specific-class-injection`, `use-of-object-manager`, `use-of-registry`, `proxy-for-heavy-classes` |
| PHP that loads, saves or counts data | `collection-in-loop` (also saves in a loop), `count-on-collection`, `hard-written-sql` |
| A console command | `no-proxy-in-commands` |
| A helper, block or view model | `helpers`, `block-viewmodel-ratio`, `advanced-block-vs-viewmodel` |
| A payment method | `payment-interface-use-audit` |
| A `.phtml` template | `unescaped-output`, `advanced-block-vs-viewmodel`, `deprecated-escaper-usage`, `inline-styles` |
| `di.xml` | `di-area-scope`, `preferences`, `same-module-plugins`, `magento-framework-plugin`, `no-proxy-in-commands`, `proxy-for-heavy-classes` |
| A Knockout `.html` template (`web/template/`) | `inline-styles` |
| Layout XML | `cacheable` |
| `crontab.xml`, `cron_groups.xml` | `cron-integrity`, `orphaned-cron-group` |
| `webapi.xml` | `anonymous-api-exposure`, `get-write-antipattern` |
| `acl.xml`, `menu.xml`, admin controllers | `broken-acl` |
| `indexer.xml`, `mview.xml`, `db_schema.xml` | `indexer-circular`, `orphaned-mview`, `missing-foreign-key` |
| `events.xml`, an observer class | `high-frequency-observer` |
| `queue_consumer.xml`, `communication.xml` | `queue-consumer-integrity` |
| `module.xml`, module registration | `unused-modules` |
| Any XML configuration or layout file | `xml-schema-validation` (a sponsors edition rule: without it, validate the file against its XSD) |
| `composer.lock`, a Magento version (audit only) | `magento-version-security` |

Several rules are cross-file: a `crontab.xml` job must point at a class and
method that exist; an mview subscription at a table and column that exist; a
queue handler at a real method; an ACL reference at a declared resource. Open
the other file and look. Do not assume.

A self-check is a best effort on the files you touched. It is not a guarantee
for a whole project, and you should say so if the user asks for a full audit:
that is what EasyAudit is for.

## Working method

1. **Confirm the finding applies** to the code as it is now. Follow the
   playbook's "How to confirm" when it has one, read its edge cases, and [`known-false-positives.md`](known-false-positives.md) when
   EasyAudit is older than 2.2.0.
2. **Edit** as the playbook describes. Read the surrounding code first.
3. **`php -l <file>`** after editing PHP; check XML is well-formed after editing XML.
4. **Re-run the check** (EasyAudit, or re-read against the playbook). A finding
   you fixed must be gone. A different finding appearing elsewhere is follow-on
   work, not a failed fix.
5. **Say what you left alone and why** when a playbook's edge case applies.

Limits:

- Fix what your change introduced. Findings that were already there are not
  yours to fix unless the user asked; mention them in one line instead.
- Never edit `vendor/`, `generated/`, `var/`, `pub/static/` or `setup/`.
- Ask before changing a database schema, removing a module, deleting a cron job
  or an API route, or touching a payment method. These need a human decision.
- Do not run `bin/magento` commands unless the user has a working install and
  agreed; say which command they should run instead.

## Project profile

A project can keep its decisions in `var/archmage/profile.json`, so that a
finding judged once is not judged again in every session:

```json
{
  "disabled_rules": ["inline_styles"],
  "accepted": [
    {"rule": "useCacheable", "file": "app/code/Acme/Shop/view/frontend/layout/default.xml",
     "reason": "this page is never served by Full Page Cache", "by": "Jane Doe", "date": "2026-12-10"}
  ]
}
```

- `disabled_rules`: EasyAudit rule ids (as in [`rules.tsv`](rules.tsv)) the
  project does not want checked.
- `accepted`: one entry per rule and file, the path relative to the project
  root. It covers every finding of that rule in that file.

The hook applies the profile by itself. When you check by hand or audit, read
the file first and apply it yourself:

- Skip a disabled rule. Report an accepted finding as "accepted (reason, by
  whom)", in its own count: it is neither a false positive nor a fix to make.
- **Write to the profile only when the user asks**, and always with the reason
  and the name of the person who decided. Never disable a rule or accept a
  finding on your own to make a check pass.
- `var/` is normally not tracked by git, so the profile is local to one
  machine: it is not shared with the team and CI does not see it. Before you
  create the file, run `git check-ignore -q var/archmage/profile.json`. If it
  is not ignored, tell the user before writing.

## Auditing a module

When the user asks for an audit, or asks you to judge the findings of a scan
rather than fix your own change, work on the whole path and on every finding.

1. **Scan the whole path**, then count the results with
   [`summarize.py`](summarize.py) instead of writing your own script:

   ```bash
   python3 <this skill's folder>/summarize.py <tmp>/archmage.sarif
   ```

   It prints the counts by rule and level, by level, and by file. It also reads
   the JSON report of the sponsors edition (`--format=json`). Note the
   EasyAudit version (`<easyaudit> --version`).
2. **Read the playbook of a rule before judging any of its findings**: "When
   this fires", "How to confirm", the edge cases, and the entries for that rule in
   [`known-false-positives.md`](known-false-positives.md). Many questions you
   are about to work out from the code are already answered there.
3. **Open the code of each finding** (or of a sample you state, when there are
   hundreds of the same kind) and give it one verdict:

   | Verdict | Meaning |
   |---|---|
   | True positive | The pattern the rule describes is in the code. Legacy code is a true positive. So is a defect inherited from a parent class, a dependency or badly written third-party code: say where it comes from, do not excuse it. |
   | False positive | The tool is wrong: the pattern is not there, or the playbook says this case must be left alone. Nothing else is a false positive. |
   | Not judged | You could not check (class outside the scanned code, no `vendor/`). Say so. |

4. **Do not downgrade a true positive to "no impact" or "cosmetic" on the
   reading of the code alone.** Impact is a measurement: a profile, a query
   log, cache headers. Without one, write "impact not measured". A finding the
   user may choose to accept is still a true positive.
5. **Report per rule**: detections, true positives, false positives with the
   reason and the known issue if there is one, what you did not judge. Console
   counters can be higher than the number of report entries: detections on
   consecutive lines are merged into one entry. Only the JSON report says how
   many (a `count` field, the "detections" column of `summarize.py`); SARIF
   does not carry it.
6. A false positive that is not in `known-false-positives.md` is worth an
   issue on `crealoz/easyaudit-cli`. Draft it and ask the user before posting.

To fix what the audit found, rule by rule, use the `archmage-remediate` agent.

## Using the fixer (sponsors edition only)

Some playbooks say `sponsors_fixer: yes` or `partly`. If the user has the
EasyAudit sponsors edition (`<easyaudit> --help` lists `fix-apply`), it can
generate those changes as patches. Use it when there are many findings of the
same kind, and only like this:

1. Scan to JSON: `<easyaudit> scan <path> --format=json --output=<tmp>/archmage.json`
2. Generate patches: `<easyaudit> fix-apply --patch-out=<tmp>/patches --scan-path=<path> <tmp>/archmage.json`
3. Read every patch. Apply the ones that are right with `git apply` (or `patch -p1`).
4. Scan again before generating more patches. A patch made before an edit to the
   same file is stale: discard it, never apply it.

The fixer only writes patch files; it does not change code. Without the
sponsors edition, the "Fix by hand" recipe in each playbook does the same job.

## Rule index

`rules.tsv` is the full mapping. Each playbook's header lists its rule ids, the
kind of file it applies to, and whether the sponsors fixer covers it.
