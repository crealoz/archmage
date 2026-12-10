# Using Archmage with other coding agents

Claude Code users install Archmage as a plugin and get the hook that runs the check after every turn.
Any other agent that reads project instructions (Cursor, Codex, Copilot, Gemini CLI and others) can use
the same playbooks. Clone this repository somewhere on the machine and paste the block below into the
project's `AGENTS.md` (or the file your tool reads), replacing the path.

```markdown
## Magento checks (Archmage)

This is a Magento 2 project. After you edit PHP, phtml, XML or Knockout `.html` files in a module, and before you say
you are done, check what you changed:

1. Read `/path/to/archmage/skills/archmage/SKILL.md` and follow it.
2. If EasyAudit is available (`vendor/bin/easyaudit`, or `easyaudit` on the machine), run
   `easyaudit scan <module path> --format=sarif --output=<tmp file>` and keep the results on the files
   you edited. Otherwise self-check those files against the playbooks listed in that file.
3. Fix what your change introduced, using the playbook for each rule in
   `/path/to/archmage/skills/archmage/playbooks/`. Mention older findings; do not fix them unasked.
4. If `var/archmage/profile.json` exists, skip the rules it disables and the findings it accepts.
   Write to it only when I ask.
5. Tell me in one line what you checked.
```

Without a hook, the check is an instruction the agent may skip. Asking "did you run the Archmage check?"
at the end of a task is a cheap habit.
