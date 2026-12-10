---
processor: HighFrequencyObserver
rules: highFrequencyObserver
file_type: xml
sponsors_fixer: no
---

# HighFrequencyObserver

## When this fires
An `events.xml` declares an observer on an event Magento dispatches on every
request, or once per block rendered, per model loaded or per collection
loaded: `controller_action_predispatch`, `controller_action_postdispatch`,
`controller_front_send_response_before`, `layout_load_before`,
`layout_generate_blocks_*`, `core_layout_render_element`,
`view_block_abstract_to_html_*`, `model_load_*`, `model_save_*`,
`core_collection_abstract_load_*`, and any event ending in `_load_before` or
`_load_after`. The observer runs as many times as the event fires. Added to
EasyAudit after 2.1.0.

**This is an inventory to review, not a defect.** The finding is low and says
nothing about what the observer does. An observer declared with
`disabled="true"` is not listed.

## How to confirm
Open the observer class named in the message and read `execute()`.

1. **It returns early when it does not apply**: a test on the route, the
   entity type or a flag in the first lines, before any other work. An
   observer on `model_load_after` that starts with
   `if (!$object instanceof Product) { return; }` costs almost nothing.
2. **It does no query per call**: no `load()`, `getById()`, `getList()`,
   collection, or `ScopeConfigInterface` read with a store lookup, on the path
   taken every time.
3. **Its constructor is light**: the observer is built the first time the
   event fires. A session, a collection or a repository in the constructor is
   paid on every request (see
   [`proxy-for-heavy-classes.md`](proxy-for-heavy-classes.md)).

All three hold: nothing to fix. Report the observer as reviewed, with one line
on why it is cheap. Do not call it a problem, and do not call it harmless
beyond what you read: the cost is a measurement (a profile), and without one
write "impact not measured".

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). When one of
the three tests fails, in order of preference:

1. **Use a more specific event.** `catalog_product_load_after` instead of
   `model_load_after`; `controller_action_predispatch_<route>_<controller>_<action>`
   instead of `controller_action_predispatch`. Change the `<event name>` in
   `events.xml`; the observer class does not move.
2. **Declare it in the area it serves.** Move the node from `etc/events.xml`
   to `etc/frontend/events.xml` or `etc/adminhtml/events.xml` when the
   observer only matters there. Cron, API and console runs stop paying for it.
3. **Add the early return** as the first statement of `execute()`, before any
   dependency is used.
4. **Replace it with a plugin** on the one method concerned, when the observer
   exists for a single class.
5. **Take the query out of the path**: keep the result in a property for the
   length of the request, or load once for the whole collection in a
   `*_collection_load_after` observer instead of once per model.

Changing which event an observer listens to changes when it runs: tell the
user which cases stop being covered.

## Integrity check
- Re-run the check. After options 1 or 4 the finding is gone; after options 2,
  3 or 5 it stays, since the event is the same: say so.
- Exercise the page or the entity the observer was written for, and confirm it
  still does its job.
- On the target Magento install: `bin/magento cache:clean config`.
