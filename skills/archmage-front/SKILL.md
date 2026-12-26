---
name: archmage-front
description: Use when writing or changing what a Magento 2 / Adobe Commerce / Mage-OS storefront shows (phtml templates, Knockout templates, layout XML, LESS, Tailwind, Alpine, storefront JavaScript) in a Luma, Hyvä or Breeze theme, or when the Archmage hook reports a new CSS class. Writes HTML with the CSS the project already has, adds CSS only when nothing fits, and checks the result on a phone width. Not for admin screens, nor for headless storefronts.
---

# Archmage Front

A page looks right when it looks like the rest of the shop. The CSS that does this is already in the
project: find it, use it, and add to it only when nothing fits.

## Method

1. **Look at what exists.**

   ```bash
   python3 <this skill's folder>/css.py inventory --root <magento root> --theme <Vendor/name> --module Magento_Sales
   ```

   `--module` is the Magento module that owns the page you add to. You get the theme's parents and variables, how its
   templates write a button, a table, a field, and where the CSS of each class is. Without `--theme`, every theme that
   no other one extends. Ask the user which themes count when several could.
2. **Read the notes of the theme**: [Luma](themes/luma.md), [Hyvä](themes/hyva.md) or [Breeze](themes/breeze.md). Only those in use.
3. **Open the existing template closest to yours** and start from its structure: same tags, same classes, same
   order. An existing block that does nearly the job is a better start than a blank file.
4. **Write.** The template asks its view model and decides nothing: no query, no price computed, no ObjectManager.
   Every output is escaped, every text goes through `__()`. Each state has its own rendering.
5. **Check the classes.**

   ```bash
   python3 <this skill's folder>/css.py check --root <magento root> <the files you wrote>
   ```

   For each class it lists: replace it with one the project has, drop it, or keep it and say why in one line.
6. **Look at it**, at 390 and 1280 pixels, in each theme. See below.

## When may CSS be new

In this order; stop at the first that works:

1. a class or a combination of classes the theme already uses for the same thing;
2. a variable, a mixin or a utility of the theme, on an existing class;
3. a new class, made only of the theme's variables, in the module's own stylesheet.

Never a `style` attribute, a colour written by hand, a copy of a theme's stylesheet, or an edit in `vendor/`.
A class that only serves a script or a test needs no CSS: prefer a `data-` attribute.
"No CSS and no other use" is what the script can see: a class set by a script it cannot read, or by content typed in
the admin, may be right. To keep one for good, the user can accept `archmageNewCssClass` in the project profile.

## On a phone

- The first thing read is the state and the one thing to do. The rest comes after.
- A finger needs 44 pixels. Two actions side by side must still fit at 320 pixels with their longest text.
- A long word, a long price, a table: nothing may make the page scroll sideways.
- `inputmode`, `autocomplete` and a visible `<label>` on each field. 16 pixels at least in a field, or iOS zooms.
- Something to show to a person or a scanner (a code, a ticket): large, dark on white in every theme, the number
  written under it, and readable without JavaScript.

## With JavaScript

- The page says the essential without it. The script adds comfort: live update, preview, full screen.
- An action has four moments: before, in progress (button disabled), done, refused. Show the message of the answer
  next to the field, in a `role="alert"` or `aria-live` element.
- Send `form_key` with every POST. Plan for the network that fails: say so, keep what was typed.

## With a contract

When the module has an `archmage-contract.json`, the data is not your concern:

- Your templates are `view/frontend/templates/<view>.phtml`, and `.../hyva/<view>.phtml` for Hyvä. They read
  `$block->getData('view_model')`, of the type `ViewModel\<View>Interface`. Your layout files pass it:
  `<argument name="view_model" xsi:type="object">Vendor\Module\ViewModel\<View>Interface</argument>`.
- An action answers `{"ok": true, "data": {...}}`, the same names as `toArray()`, or, with a status of 4xx,
  `{"ok": false, "error": "...", "message": "..."}`.
- Look at your work on the preview, before the data exists:
  `/<vendor>-<module>-preview/sheet?view=<view>`, with `&template=hyva/<view>` and `&___store=<code>` for another theme,
  `&error=<error>` to make the actions fail, `&do=fill|<selector>|<text>;click|<selector>` to play the script.
- Put every message of `errors` in each file of `i18n/`, word for word: a test of the module compares them.
- `elsewhere` lists the places the preview does not show. Read their templates in each theme: does the longest text wrap, or
  is it cut? Add the CSS now, and say in your report which ones are still to be looked at.
- **Do not change the contract, nor work around it.** A field is missing, a state makes no sense: stop and say so.
- Write only in `view/frontend/` and `i18n/`.

## Looking at the page

Use the browser tools you have. Without any, a headless Chrome:

```bash
google-chrome --headless=new --hide-scrollbars --virtual-time-budget=15000 --window-size=1750,2600 \
  --screenshot=<tmp>/sheet.png "<url>"
```

Then read the image. Its window is never narrower than 500 pixels: a "390 pixels" capture is a cut page. Use the sheet, whose
frames have their real width (`?url=/some/page&width=390` for a real page), or the browser's device mode.

If you could not look at the page, say so. Do not write that it displays well.
