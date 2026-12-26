# Breeze (Swissup) and its children

- It keeps Luma's pages, blocks and templates and replaces the JavaScript: read [luma.md](luma.md) first. Luma's templates work as they are.
- **Layout**: a file with the prefix `breeze_` applies to Breeze only: `breeze_default.xml`, `breeze_catalog_product_view.xml`.
- **CSS**: `source/_module.less` is **not** read. Write `view/frontend/web/css/breeze/_default.less` (every page) or
  `_checkout.less`, each rule under `& when (@critical) { }` (visible at once) or `& when not (@critical) { }` (the rest):
  without a guard it is output twice. To share rules with Luma, put them in a mixin that both files call.
- **JavaScript**: Cash instead of jQuery, without its less common functions. Either keep Luma's script and allow it, in
  `breeze_default.xml`:

  ```xml
  <referenceBlock name="breeze.js">
      <arguments>
          <argument name="better_compatibility" xsi:type="array">
              <item name="Vendor_Module" xsi:type="boolean">true</item>
          </argument>
      </arguments>
  </referenceBlock>
  ```

  or write a component in `web/js/breeze/`. A plain script without jQuery needs the first only.
- **Check**: `?breeze=1&compat=1` with the debug mode on names, in the console, the scripts it took.

These notes come from Breeze's documentation (December 2026) and were not tried on a shop: check them on the installed version.
