# Hyvä and its children

- **Layout**: each handle also exists with the prefix `hyva_`, applied after it and only in a Hyvä theme. One module serves both:
  Luma's block in `<handle>.xml`; in `hyva_<handle>.xml`, the same block with another template
  (`<referenceBlock name="..." template="Vendor_Module::hyva/name.phtml"/>`). The containers are not always Luma's: open
  the theme's own layout and template of the page before you choose where to put the block. If the parent is a template
  that prints its children by name, a block without `getChildHtml` for it never shows.
- **CSS**: Tailwind utilities, and the theme's components in `web/tailwind/components/` (`btn btn-primary`, `card`,
  `form-input`, `form-select`...). Only the scale and the colours of the theme: `w-[137px]` or `text-[#333]` are new CSS.
- **Module styles**: a class used nowhere yet needs a build, and Tailwind must read your templates. Create
  `view/frontend/tailwind/module.css` with `@source "../templates";`, and register the module so that it enters
  `app/etc/hyva-themes.json` (`bin/magento hyva:config:generate`). Older modules use `tailwind.config.js` instead: look
  at the installed theme's version. Then `npm run build` in the theme's `web/tailwind`: ask first, it changes the theme's `web/css/styles.css`.
- **JavaScript**: Alpine, written for its CSP build, which runs everywhere:
  - `x-data="name"` without parentheses, registered with `Alpine.data()` on the `alpine:init` event;
  - in attributes, only the name of a property or a method: no `!open`, no `a = b`, no `f(x)`, no ternary;
  - no `x-model`: `:value` and `@input`;
  - after each `<script>`: `<?php $hyvaCsp->registerInlineScript() ?>`.
  - Helpers: `hyva.getFormKey()`, `hyva.getCookie()`, `window.dispatchMessages([{type: 'error', text: ...}])`.
- **No** RequireJS, jQuery, Knockout or `data-mage-init`.
- **Icons**: `Hyva\Theme\ViewModel\HeroiconsOutline`, through `$viewModels->require(...)`.
- If Hyvä's own skills are installed (`hyva-alpine-component`, `hyva-compile-tailwind-css`), use them for these two parts.
