---
processor: AnonymousApiExposure
rules: anonymousApiExposure
file_type: xml
sponsors_fixer: no
---

# AnonymousApiExposure

## When this fires
A `webapi.xml` route declares `<resource ref="anonymous"/>` and has **no
preceding `<!-- justification: … -->` comment**. Anonymous access without a
written rationale is the single most common source of unintended public APIs.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

### Option A — replace `anonymous` with a real ACL resource (preferred)
1. Identify the right ACL: open the module's `etc/acl.xml` and pick a
   resource id whose semantics match the route (e.g. `Vendor_Module::view`
   for a GET, `Vendor_Module::manage` for a mutation).
2. If no fitting ACL exists yet, declare it under
   `<resource id="Vendor_Module::resource_id" title="…" sortOrder="…"/>` in
   `etc/acl.xml`.
3. In `webapi.xml`, replace `<resource ref="anonymous"/>` with
   `<resource ref="Vendor_Module::resource_id"/>`.

### Option B — keep `anonymous`, add justification
If the route legitimately must be public (storefront catalog, guest checkout,
payment callback), keep `anonymous` and prepend:

```xml
<!-- justification: <one-line reason — e.g. "Stripe webhook callback; verified via signature in handler"> -->
<route url="/V1/…" method="POST">
  <resource ref="anonymous"/>
  …
</route>
```

## Integrity check
- Re-run the check to confirm the finding cleared.
- For Option A: integration-test the route as an authenticated client with the
  ACL granted; confirm 200. As an anonymous client; confirm 401.
- For Option B: confirm an unauthenticated client still gets 200.
