# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Archmage is a Claude Code plugin (also usable from other agents via `docs/agents-snippet.md`) that
makes a coding agent check the Magento 2 code it just edited, and builds admin modules from a spec.
It is mostly prose: five skills, 34 playbooks and three agent prompts. The executable code is the hook
(`hooks/archmage_hook.py`), the module generator (`skills/archmage-build/generate.py`), the contract
script (`skills/archmage-lead/contract.py`), the CSS script (`skills/archmage-front/css.py`) and a
report summary script (`skills/archmage/summarize.py`), all Python 3, standard library only. There is no build step and no dependency to install.

It is the companion of EasyAudit (`../easyaudit-cli`, sponsors edition in
`../easyaudit-cli-sponsors`), which is optional at runtime: Archmage never installs or downloads it.

## Commands

```bash
tests/hook-test.sh                                                           # hook, playbook mode
tests/generate-test.sh                                                       # module generator (php -l when PHP is there)
tests/contract-test.sh                                                       # contract between front and back
tests/css-test.sh                                                            # CSS inventory and check
EASYAUDIT_CMD="php ../easyaudit-cli/bin/easyaudit" tests/hook-test.sh        # plus EasyAudit mode
claude plugin validate .                                                     # manifests
claude --plugin-dir .                                                        # try it in a Magento project
```

`tests/hook-test.sh` is one bash script of sequential assertions, not a test framework: there is no
single-test selector. The EasyAudit block only runs when `EASYAUDIT_CMD` is set, so a plain run
does not cover the scan, the changed-lines filter, the playbook lookup or accepted findings.

The script also checks that playbooks and `rules.tsv` agree and, in EasyAudit mode against a
checkout, that every rule id of the CLI has a playbook. `.github/workflows/tests.yml` runs it on
every pull request: playbook mode on two Python versions, EasyAudit mode against the default
branch of `crealoz/easyaudit-cli`.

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
| PostToolUse on Write/Edit/MultiEdit/NotebookEdit/Bash | `record` | Appends the path to `<session>.edits` if `is_magento_file()`. For Bash, only the files `generate.py` says it wrote. |
| Stop | `after-edit` | Checks the recorded files, may return `{"decision":"block"}` to send the agent back. |

State lives in `$CLAUDE_PLUGIN_DATA` (fallback: `<tmp>/archmage`) as `<session>.edits` and
`<session>.rounds`, cleared at the end of each turn.

`after-edit` has two modes, chosen by `find_easyaudit()`:

- **Playbook mode** (no EasyAudit): blocks once with a checklist built from the "When this fires"
  section of every playbook whose `file_type` matches the edited files. Never blocks a second time
  (`stop_hook_active`).
- **EasyAudit mode**: scans the whole project to SARIF, keeps findings on edited files, then splits
  them with `git diff -U0 HEAD` into "mine" (on changed lines) and "older" (elsewhere in the
  edited files). A "mine" finding moves to "older" when the HEAD version of its file, scanned
  alone (`already_in_head()`), has at least as many of the same rule and message: the agent only
  touched the line. A cross-file rule vanishes in that scan, so it stays "mine"; so does every
  finding of a kind the agent added one more of. Blocks only for "mine", sorted by SARIF level, with the inlined text of up to 3
  playbooks, at most `MAX_ROUNDS` (3) times per turn, and only once when nothing but `note`s is
  left. A finding already shown, in a file untouched since, was left on purpose: it is not listed again and does not block
  (`.rounds` keeps the file hashes); an `error` comes back as long as any edited file changed. The message says how to accept a finding in the profile. "Older" findings are listed in that
  message; when they are alone they go to the user as a `systemMessage` and never block. An
  untracked file or a project without git counts as entirely changed. Levels come from the
  SARIF; do not add a severity table here.

Both modes apply the project profile, `var/archmage/profile.json` in the Magento project
(`load_profile()`): disabled rule ids and accepted (rule, file) pairs are dropped before anything
is reported. `session-start` warns when that file is not valid or not ignored by git. Its format
is documented in `SKILL.md` ("Project profile") and `README.md`; keep the three in step.

Invariant: **a hook must never break a session.** Every failure path ends in a silent `exit 0`;
a failed or timed-out scan releases the agent with a `systemMessage`. Keep it that way, and keep
the hook standard-library only.

### Playbooks are data the hook parses

The hook reads the playbooks, so their format is a contract, not just style:

- Frontmatter `file_type:` is one or more of `php`, `phtml`, `html`, `di`, `xml`, comma-separated
  (what `file_kind()` returns; `di` means a file named `di.xml`, `html` a Knockout template under
  `web/template/`), or `composer` for a project-wide rule on `composer.lock`
  that no edit causes: such a playbook never appears in a self-check, on purpose.
- The heading `## When this fires` must exist verbatim; its first 420 characters become the
  checklist line in playbook mode, so the opening sentences must state the pattern on their own.
- Frontmatter is stripped before a playbook is inlined into a block message.
- `sponsors_fixer:` is `yes`, `partly` or `no`.

Playbooks follow one of two templates. With a fixer (`yes`/`partly`): When this fires, Fix by
hand, Edge cases, Check, Faster path (with a warning there when a fixer patch can be wrong).
Without: When this fires, How to confirm, Workflow, Integrity check. `## How to confirm` is the
one title for "is this finding real": write it from what the EasyAudit processor actually tests
(`../easyaudit-cli/src/Core/Scan/Processor/`), and leave it out when there is no test to describe.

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

### The generator

`skills/archmage-build/generate.py` turns a JSON spec into a module, from `templates/{tests,code}/{entity,order-field}`.
Two steps, tests then code; the second refuses to run before the first. `%%{name}` is a value, `%%[flag … %%]flag`
a conditional block, `__Entity__` in a file name a value too.

- Its last output line, `<n> files written to <absolute module path>`, is a contract with the hook
  (`generated_files()`), like the list of relative paths before it.
- Each step saves its spec in the module. A second run builds both specs with the current templates and merges
  the difference into the files (`plan_change()`): changing a template does not update existing modules.
- A template change needs its unit test in `templates/tests/`, and a check in a real Magento: `tests/generate-test.sh`
  only proves that the files are well-formed.

### The contract and the preview

`skills/archmage-lead/contract.py` turns a JSON contract (what a view shows, its states, actions, errors, examples) into
the interface of each view model, red tests, and a throwaway `<Module>Preview` module. It imports `generate.py` for its
template engine and helpers.

- `FILLED` lists what is written once and then belongs to the back; everything else follows the contract at each run.
- A contract is refused when its examples leave out a state, a null, a free price, a longest text, an empty or a long list, or
  when it does not say where else the data shows up and what each refusal tells the customer: these are the late fixes, the
  last three measured on a real run in December 2026. Do not relax it to make a contract pass.
- The preview answers in developer mode only, and `--clean` removes only a folder that holds `archmage-preview.json`.

### The CSS check

`skills/archmage-front/css.py` reads sources, never compiled CSS: Tailwind's output already holds the class the agent just added.
The project is what HEAD holds for the changed files, the disk for the others. The hook calls `check --json` for
storefront files and reports each new class as a `note`, rule `archmageNewCssClass`. That id is ours: it is not in `rules.tsv`,
has no playbook, and its guide is the `archmage-front` skill. Like any rule, the project profile can accept or disable it.
Measured in December 2026: every class of Luma's compiled CSS was found; 38 of 806 for Hyvä were not, from an npm package
that was not installed.

### Skill, agent, snippet

- `skills/archmage/SKILL.md` is the single source for how to check, the working limits (what
  needs a human decision, directories never to edit) and the audit verdict grid.
- `agents/archmage-remediate.md` loads the skill and only adds the whole-codebase method. Do not
  restate skill rules there.
- `docs/agents-snippet.md` is the hook-less equivalent for other agents.

The playbook count (34) appears in `README.md` and in the `description` of `SKILL.md`; update
both when a playbook is added.

`summarize.py` reads SARIF (every edition) and the JSON report (sponsors edition only; the free
CLI writes SARIF only). The merged-detections `count` exists in JSON alone.

## Conventions

- Text is written for an agent to act on: plain, short sentences, imperative. Playbooks must stay
  complete without EasyAudit and without the sponsors fixer ("never required").
- Releases bump `version` in `.claude-plugin/plugin.json`, in a commit named `Archmage <version>`
  on a `release/<version>` branch. Other commits are `issue <n> - <what changed>`.
