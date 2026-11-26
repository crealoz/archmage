---
processor: GetWriteAntipattern
rules: getWriteAntipattern
file_type: xml
sponsors_fixer: no
---

# GetWriteAntipattern

## When this fires
`webapi.xml` declares `method="GET"` for a route whose target service method
implies mutation (`save…`, `delete…`, `set…`, `update…`, `create…`). Mutating
GETs are caching hazards, CSRF-vulnerable, and a violation of REST semantics.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. Determine the correct verb from the service method semantics:
   - `create…` → `POST`
   - `set…` / `save…` (creates-or-replaces) → `PUT`
   - `update…` → `PUT` (or `PATCH` if you publish the partial-update form)
   - `delete…` → `DELETE`
2. In `webapi.xml`, change `<route … method="GET">` to the right verb.
3. Update consumers (mobile apps, integrations, internal scripts) — a `GET` →
   `POST` swap is a breaking API change. Coordinate with the user before
   committing.

## Integrity check
- Re-run the check to confirm the finding cleared.
- Test the route via curl with the new verb; confirm the service still works.
- Document the verb change in CHANGELOG and your API release notes.
