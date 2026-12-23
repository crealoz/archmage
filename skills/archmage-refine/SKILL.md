---
name: archmage-refine
description: Use after archmage-build has generated a Magento 2 module, or when the user asks to review a generated module and suggest improvements. Compares the code with the business need, proposes a short ranked list of improvements, and applies only the ones the user picks. Not for Magento anti-patterns or EasyAudit findings (archmage skill), nor for cleaning up legacy code (archmage-remediate).
---

# Archmage Refine

A generator writes what every module of its kind needs. It does not know how these
people work. Find where the module fails or slows them down, and propose the fix.
Propose first: **change no file until the user has chosen.**

## 1. Gather

- The business need, in the user's words, and the spec given to the generator
  (`archmage-spec.json`, in the module). If the
  need is in neither the conversation nor the request, ask for it: without it there is
  nothing to compare the code with.
- The module. Read the files that decide something: services, repository, controllers,
  plugins, view models, option sources, templates, UI components, `webapi.xml`,
  `acl.xml`, `db_schema.xml`. Skip interfaces, buttons, registration.
- What the user has imposed (names, signatures, tests). It is not up for review. If a
  proposal needs to change it, say so in the proposal.

## 2. Look for gaps

Take each person or system in the need and follow their work from start to end through
the code: what they click or send, what is checked, what is stored, what they see next.
Then do it again when things do not go as planned: a record changes state, disappears,
is used twice, or the same action is repeated or undone. Ask at each step:

- **Need**: is each sentence of the need covered, everywhere it applies?
- **Outcome**: does the person end up where they expect, with a message they understand?
- **Consistency**: do the page, the grid, the mass action and the API obey the same rules?
- **Rights**: can each role do its job, and nothing more?
- **Volume**: what does this do with the number of records this shop will have?
- **Traces and data**: will someone need to know who did what, or get a value back?

Leave out:

- what the `archmage` skill or EasyAudit reports: rules and anti-patterns are their job;
- style, naming, refactoring with no visible effect;
- features nobody asked for, unless the need cannot be met without them.

## 3. Prove each one

Before you keep a proposal, trace it in the code, Magento's own included: which call,
which condition, which result. Reread the lines as if you wanted to refute it. Drop it if
you cannot name a concrete situation and what goes wrong in it. If one fact needs a running
shop to settle, keep the proposal but say what is unproven.

## 4. Propose

At most seven, the most useful first. Fewer is better, and "nothing worth changing" is a
valid result. For each:

> **1. <what the person will be able to do, or what stops failing>**
> - Situation: who does what, and what happens today (`file:line`)
> - Change: what to write, in one or two sentences
> - Size: small (one file), medium (a few files), large (schema, API or new screen)
> - Kind: defect | improvement
> - Belongs to: **generator** or **project**

**Belongs to** decides where the fix is worth making. *Generator*: any module built from
the same bricks has the problem, whatever the entity. *Project*: it comes from the way
this shop works.

Then, separately, the **questions** only the user can answer, when the need is silent and
the answer would change the code. Do not turn a question into a proposal.

End by asking which ones to apply.

## 5. Apply what was chosen

- One proposal at a time. For a change of behaviour, write the test first and see it fail.
- Never edit a test the user supplied to make it pass.
- Run all the tests, then the `archmage` check on the files you edited.
- For a *generator* item, fix the module, and tell the user it is worth reporting to
  Archmage. If you are working in the Archmage repository itself, fix the template in
  `skills/archmage-build/templates/` and run `tests/generate-test.sh`.
- Report what changed, what was left out, and the `bin/magento` commands to run.
