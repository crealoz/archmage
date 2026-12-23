# Luma, Blank, and their children

- **Layout**: `view/frontend/layout/<handle>.xml`.
- **CSS**: LESS. A module's styles are in `view/frontend/web/css/source/_module.less`, collected by the theme. Put the
  rules under `& when (@media-common = true) { }`, and the wide screen in
  `.media-width(@extremum, @break) when (@extremum = 'min') and (@break = @screen__m) { }`. Phone first.
- **Reuse**: variables of `lib/web/css/source/lib/variables/` (`@indent__base`, `@color-gray40`, `@font-size__s`), mixins
  `.lib-...()`, and models: `&:extend(.abs-... all);`. An `.abs-` class never works in HTML.
- **Usual blocks**: `block > block-title + block-content`; a form is `fieldset > field > label + control`, with `required`
  on the field; buttons are `action primary` and `action secondary` in `actions-toolbar`; messages are
  `message success|error|notice|warning > div`; a table is `table-wrapper > table.data.table` with `data-th` on each cell: this
  is what turns it into a list on a phone.
- **JavaScript**: RequireJS. `data-mage-init` or `<script type="text/x-magento-init">` starts a module of `web/js/`.
  No inline script: the strict CSP blocks it on payment pages. Validation: `data-validate='{"required":true}'` in a form with
  `data-mage-init='{"validation":{}}'`.
- **See a change**: `cache:flush`. For LESS, also delete the theme's `pub/static/frontend/<theme>` and
  `var/view_preprocessed/pub/static/frontend/<theme>`, once the user agrees: these files are rebuilt on the next page.
