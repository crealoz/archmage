---
processor: BlockViewModelRatio
rules: blockViewModelRatio
file_type: php
sponsors_fixer: no
---

# BlockViewModelRatio

## When this fires
More than half of the PHP classes of a module are Block classes. A high
ratio means the module is built on the legacy Block-as-controller pattern. Templates likely contain heavy logic that should
be in ViewModels (see also [`advanced-block-vs-viewmodel.md`](advanced-block-vs-viewmodel.md)).

## How to confirm
EasyAudit counts the PHP files under `Block/` against all the PHP files of
the module, and reports the module above 50%. It does not open the blocks.

1. Count both yourself to check the figure in the message:
   `find <module> -path '*/Block/*' -name '*.php' | wc -l` against
   `find <module> -name '*.php' | wc -l`.
2. Open a sample of the blocks. Blocks that only declare a template, a grid or
   a button (admin grid and form containers, widget wrappers) carry no logic to
   move: the ratio is high and there is nothing to fix. Say so.
3. The finding stands when blocks load data: collections, repositories,
   `ScopeConfigInterface`, or public methods that compute what the template
   prints.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). This is a
**module-level architectural finding** — not actionable per file. Triage:

### Step 1 — confirm the finding
See "How to confirm" above. Stop here if the blocks are pure containers.

### Step 2 — pick the highest-cost templates first
If EasyAudit is available, run a focused scan:
```
easyaudit scan app/code/Vendor/Module --format=sarif --output=report/module.sarif
```
Otherwise read the module's templates directly.
Look at `advancedBlockVsVM` / "Potential Data Crunch in Template" findings
within that module. Those are the templates that benefit most from ViewModel
extraction.

### Step 3 — apply the per-template ViewModel migration
Follow [`advanced-block-vs-viewmodel.md`](advanced-block-vs-viewmodel.md) for
each heavy template. The ratio improves naturally as you ship ViewModels.

### Step 4 — set a target
Discuss with the user: "the goal is X% of blocks have a paired ViewModel"
(typical target: 30–50% for a feature-rich module). Track progress by re-running
the scan.

## Integrity check
- Re-run the check after each batch of ViewModel extractions; the ratio should improve.
- Existing functional tests must still pass.
