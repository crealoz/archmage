# Archmage

**The afterEdit plugin for your coding agent.**

Your agent writes Magento 2 code fast. The Archmage reads it before the agent says "done", and
has notes: an `around` plugin that should be an `after`, a cron job pointing at a method that
does not exist, a collection loaded in a loop. The agent fixes its own work, using a playbook
written for each rule, and leaves the legacy code alone unless you ask.

Magento 2, Adobe Commerce and Mage-OS. Free, MIT. Works in any agent harness.

## What is in the box

| | |
|---|---|
| **A skill** (`skills/archmage/`) | How to check a change, and 34 playbooks: what each rule looks for and how to fix it by hand. |
| **A hook** (`hooks/`, Claude Code) | At the end of each turn, checks the Magento files the agent edited and sends findings back to it. |
| **An agent** (`agents/archmage-remediate.md`) | For the other job: cleaning up an existing module rule by rule. |

## Install

### Claude Code

```
/plugin marketplace add crealoz/archmage
/plugin install archmage@crealoz
```

The hook needs `python3` on the machine (standard library only). Without it the hook does
nothing and the skill still works. It uses `git`, when the project has it, to tell the lines
the agent changed from the ones that were already there.

### Cursor, Codex, Copilot and others

Clone this repository and paste the block from [`docs/agents-snippet.md`](docs/agents-snippet.md)
into your project's `AGENTS.md`. You get the same playbooks; without a hook, the check is an
instruction the agent may skip.

## Two ways to check

**On its own.** With nothing else installed, the hook gives the agent the list of patterns that
apply to the kind of file it edited and asks it to check its change. This is a careful reading by
the agent, not a proof. It is good on the handful of files of one task.

**With EasyAudit.** [EasyAudit](https://github.com/crealoz/easyaudit-cli) is a free static
analyzer that runs these rules exactly, with no Magento install. When Archmage finds it, the hook
runs it and sends the agent back for the findings on the lines it just changed, each with the
level EasyAudit gives it (`error`, `warning`, `note`). Same result every
time, and no tokens spent on detection. Archmage looks for it in this order and never installs
or downloads anything itself:

1. the command in `ARCHMAGE_EASYAUDIT`,
2. `vendor/bin/easyaudit` in the project,
3. `easyaudit` or `easyaudit.phar` on the machine.

No PHP on your machine? Put a two-line script named `easyaudit` on your `PATH` that runs the
Docker image, mounting the project and the temp folder at the same paths:

```sh
#!/bin/sh
TMP="${TMPDIR:-/tmp}"
exec docker run --rm -v "$PWD:$PWD" -v "$TMP:$TMP" -w "$PWD" ghcr.io/crealoz/easyaudit "$@"
```

### The sponsors edition

Archmage's agent fixes findings from the playbooks. The
[EasyAudit sponsors edition](https://github.com/sponsors/crealoz) adds a local fixer that writes
many of those fixes as patches in seconds, identical on every run, which matters on a legacy
project with hundreds of findings. It also adds two integrity checks (mview subscriptions and
queue consumers). When Archmage detects it, the skill tells the agent how to use it. It is never
required.

## Settings

| Variable | Effect |
|---|---|
| `ARCHMAGE_EASYAUDIT` | Full command used to run EasyAudit, for example `php /opt/easyaudit.phar`. |
| `ARCHMAGE_HOOK=off` | Turns the hook off. The skill and playbooks remain. |

### Project profile

A project can record what it decided in `var/archmage/profile.json`, read by the hook and by the
skill:

```json
{
  "disabled_rules": ["inline_styles"],
  "accepted": [
    {"rule": "useCacheable", "file": "app/code/Acme/Shop/view/frontend/layout/default.xml",
     "reason": "this page is never served by Full Page Cache", "by": "Jane Doe", "date": "2026-12-10"}
  ]
}
```

A disabled rule is no longer checked. An accepted entry covers every finding of that rule in that
file (path relative to the project root). The agent only writes to this file when you ask.

`var/` is normally not tracked by git, so the profile stays on your machine: your team and your CI
do not see it. If git does not ignore the file, Archmage warns you at the start of the session.

## What it will not do

- **Send the agent back for old findings.** Findings in an edited file, on lines the agent did
  not change, are listed in one line and left alone. When they are the only ones, that line goes
  to you and not to the agent: a finding EasyAudit places on another line than its cause is
  visible, but it does not send the agent back to work.
- **Catch a problem that shows up in a file nobody edited.** If the agent deletes a class and a
  `crontab.xml` elsewhere still points at it, the finding sits on the untouched `crontab.xml`
  and the hook does not report it. A full EasyAudit scan in CI does.
- **Guarantee a whole project without EasyAudit.** The self-check is for the change at hand.
- **Loop forever.** One reminder per turn without EasyAudit; at most three rounds with it, one
  when only `note`s are left. What the agent chose to leave does not send it back again; you get the count.
- **Decide for you.** Removing a module, a cron job, an API route, a schema change, anything on
  a payment method: the agent is told to ask.

The first time the agent opens a playbook, your tool may ask permission to read a file outside
the project. The hook already includes the text of the playbooks for the findings it reports, so
the agent can work without it.

## Development

```bash
tests/hook-test.sh                                                  # hook, playbook mode
EASYAUDIT_CMD="php /path/to/easyaudit-cli/bin/easyaudit" tests/hook-test.sh   # plus EasyAudit mode
claude plugin validate .
claude --plugin-dir . # try it in a Magento project
```

`skills/archmage/rules.tsv` maps every EasyAudit rule id to its playbook. A new rule needs a
playbook and a line there.

## Licence

MIT. See [LICENSE](LICENSE).
