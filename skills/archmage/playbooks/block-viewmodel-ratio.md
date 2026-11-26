---
processor: BlockViewModelRatio
rules: blockViewModelRatio
file_type: php
sponsors_fixer: no
---

# BlockViewModelRatio

## When this fires
The processor counts Block classes vs ViewModel classes per module. A high
ratio (many blocks, few/no ViewModels) means the module is built on the legacy
Block-as-controller pattern. Templates likely contain heavy logic that should
be in ViewModels (see also [`advanced-block-vs-viewmodel.md`](advanced-block-vs-viewmodel.md)).

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). This is a
**module-level architectural finding** — not actionable per file. Triage:

### Step 1 — confirm the finding's relevance
Some modules legitimately have no ViewModels (admin grid modules, simple
config modules, modules whose blocks are pure containers). Re-read the module
purpose before acting.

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
