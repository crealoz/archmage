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

## How to confirm
Open the `webapi.xml` at the reported line.

1. The `<route>` has `<resource ref="anonymous"/>` among its `<resources>`.
2. There is no XML comment in the three lines above the `<route>` line.
   EasyAudit accepts any comment there, whatever it says: a comment four lines
   up, or inside the `<route>`, does not count, and the finding is real.
3. Open the service method. If it only returns public catalog or CMS data, the
   route is a candidate for Option B. If it reads or writes customer, order or
   quote data from an id passed in the URL, it is an exposure: Option A.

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
