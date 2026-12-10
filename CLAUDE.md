# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Archmage is a Claude Code plugin (also usable from other agents via `docs/agents-snippet.md`) that
makes a coding agent check the Magento 2 code it just edited. It is mostly prose: a skill, 29
playbooks and one agent prompt. The only executable code is the hook (`hooks/archmage_hook.py`,
Python 3, standard library only). There is no build step and no dependency to install.

It is the companion of EasyAudit (`../easyaudit-cli`, sponsors edition in
`../easyaudit-cli-sponsors`), which is optional at runtime: Archmage never installs or downloads it.

## Commands

```bash
tests/hook-test.sh                                                           # hook, playbook mode
EASYAUDIT_CMD="php ../easyaudit-cli/bin/easyaudit" tests/hook-test.sh        # plus EasyAudit mode
claude plugin validate .                                                     # manifests
claude --plugin-dir .                                                        # try it in a Magento project
```

`tests/hook-test.sh` is one bash script of sequential assertions, not a test framework: there is no
single-test selector. The EasyAudit block only runs when `EASYAUDIT_CMD` is set, so a plain run
does not cover the scan, the changed-lines filter or the playbook lookup.

To poke one hook action by hand, feed it the JSON payload on stdin:

```bash
echo '{"session_id":"x","tool_input":{"file_path":"/abs/app/code/V/M/Plugin/P.php"}}' | sh hooks/run.sh record
echo '{"session_id":"x"}' | CLAUDE_PROJECT_DIR=/abs sh hooks/run.sh after-edit
```

## Architecture

### The hook: three actions, one state file per session

`hooks/hooks.json` wires three events to `hooks/run.sh <action>`, which exits silently when
`ARCHMAGE_HOOK=off` or `python3` is missing, then execs `archmage_hook.py`.

| Event | Action | What it does |
|---|---|---|
| SessionStart | `session-start` | Tells the agent whether EasyAudit (and the `fix-apply` fixer) was found. |
| PostToolUse on Write/Edit/MultiEdit/NotebookEdit | `record` | Appends the path to `<session>.edits` if `is_magento_file()`. |
| Stop | `after-edit` | Checks the recorded files, may return `{"decision":"block"}` to send the agent back. |

State lives in `$CLAUDE_PLUGIN_DATA` (fallback: `<tmp>/archmage`) as `<session>.edits` and
`<session>.rounds`, cleared at the end of each turn.

`after-edit` has two modes, chosen by `find_easyaudit()`:

- **Playbook mode** (no EasyAudit): blocks once with a checklist built from the "When this fires"
  section of every playbook whose `file_type` matches the edited files. Never blocks a second time
  (`stop_hook_active`).
- **EasyAudit mode**: scans the whole project to SARIF, keeps findings on edited files, then splits
  them with `git diff -U0 HEAD` into "mine" (on changed lines) and "older" (counted, not listed).
  Blocks with the findings plus the inlined text of up to 3 playbooks, at most `MAX_ROUNDS` (3)
  times per turn. An untracked file or a project without git counts as entirely changed.

Invariant: **a hook must never break a session.** Every failure path ends in a silent `exit 0`;
a failed or timed-out scan releases the agent with a `systemMessage`. Keep it that way, and keep
the hook standard-library only.

### Playbooks are data the hook parses

The hook reads the playbooks, so their format is a contract, not just style:

- Frontmatter `file_type:` must be one of `php`, `phtml`, `di`, `xml` (what `file_kind()` returns;
  `di` means a file named `di.xml`). A playbook with another value never appears in a self-check.
- The heading `## When this fires` must exist verbatim; its first 420 characters become the
  checklist line in playbook mode, so the opening sentences must state the pattern on their own.
- Frontmatter is stripped before a playbook is inlined into a block message.
- `sponsors_fixer:` is `yes`, `partly` or `no`. A `yes`/`partly` playbook carries a "Faster path"
  section, and a warning there when a fixer patch can be wrong.

Playbooks follow the same section order: When this fires, Fix by hand, (Other rules of this
processor), Edge cases, Check, Faster path.

### Three places that must agree

- `skills/archmage/rules.tsv`: EasyAudit `ruleId`, tab, playbook file name. Exactly two
  tab-separated fields per line; anything else is skipped silently. Several rule ids map to one
  playbook (one playbook per EasyAudit processor, not per rule). A rule id missing here is reported
  by the hook with "no playbook".
- The playbook's `rules:` frontmatter line.
- The "You edited → read these playbooks" table in `skills/archmage/SKILL.md`, which is what an
  agent without the hook uses.

Adding or renaming an EasyAudit rule means updating all three. Rule ids come from the CLI and are
not uniform (`aroundToAfterPlugin`, `magento.code.use-of-registry`, `inline_styles`): copy them
from the SARIF output, do not normalise them.

`skills/archmage/known-false-positives.md` is keyed by EasyAudit version and by issue number in
`crealoz/easyaudit-cli`. When the CLI fixes or introduces a false positive, update it and the edge
cases of the matching playbook together.

### Skill, agent, snippet

- `skills/archmage/SKILL.md` is the single source for how to check, the working limits (what
  needs a human decision, directories never to edit) and the audit verdict grid.
- `agents/archmage-remediate.md` loads the skill and only adds the whole-codebase method. Do not
  restate skill rules there.
- `docs/agents-snippet.md` is the hook-less equivalent for other agents.

The count "29" (playbooks and rules) appears in `README.md` and in the `description` of
`SKILL.md`; update both when a playbook is added.

## Conventions

- Text is written for an agent to act on: plain, short sentences, imperative. Playbooks must stay
  complete without EasyAudit and without the sponsors fixer ("never required").
- Releases bump `version` in `.claude-plugin/plugin.json`, in a commit named `Archmage <version>`
  on a `release/<version>` branch. Other commits are `issue <n> - <what changed>`.
