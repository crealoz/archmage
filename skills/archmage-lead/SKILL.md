---
name: archmage-lead
description: Use when a Magento 2 / Adobe Commerce / Mage-OS feature has both logic to write and something to show in the storefront (product page, cart, customer account, order), or when the user asks for a project lead, a contract between data and rendering, or front and back in parallel. Settles the need, writes a contract, then has the back and the front built against it. Not for an admin-only module (archmage-build), nor for a change to an existing template alone (archmage-front).
---

# Archmage Lead

Two people can build the two halves of a feature at the same time when they agree first on
what passes between them. You write that agreement, get it approved, share out the work and
put the halves together. **Stay in the main conversation: only you talk to the user.**

## 1. Understand

- Ask only the questions whose answer changes the contract. Take the rest on yourself and list it.
- **Say it when Magento already does it.** A text typed on the product and followed to the order is a
  customizable option. A yes/no on the product is an attribute. Build only what is left.
- **Follow the data from end to end**: product page, cart, checkout, order, admin, emails, invoice, reorder.
  Write down each place where it must appear or survive. The place nobody mentioned is the usual late fix.
- Decide where the data is stored:

  | Attached to | Use |
  |---|---|
  | product, category, customer, address | an EAV attribute, by data patch |
  | quote, order, their items, invoice, shipment, credit memo | a column and an extension attribute; copy it from the quote to the order |
  | anything else, a third-party module included | a table of ours with a foreign key; their table stays as it is |
  | a new thing with its own admin screens | the `archmage-build` generator |

## 2. Write the contract

One `view` per block shown. In a temporary folder:

```json
{
  "vendor": "Acme",
  "module": "Engraving",
  "views": [{
    "name": "engraving_form",
    "where": "Product page, above the add to cart button",
    "elsewhere": {
      "cart": "Text and font, by Magento's item options",
      "packing_slip": "Text and font, by Magento"
    },
    "data": {
      "text": "string:20?",
      "font": {"one_of": ["script", "block"]},
      "preview_url": "url?",
      "surcharge": "price?",
      "lines": {"rows": {"label": "string", "done": "bool"}}
    },
    "states": ["empty", "draft", "locked"],
    "actions": {
      "save": {"in": {"text": "string:20"}, "errors": {"locked": "This engraving is already being made."}},
      "add_to_cart": {"by": "magento", "in": {"text": "string:20"}, "errors": {"too_long": "The engraving is limited to 20 characters."}}
    },
    "examples": {
      "empty": {"state": "empty", "text": null, "font": "script", "preview_url": null, "surcharge": "€5.00", "lines": []}
    }
  }]
}
```

- Types: `string`, `string:20` (longest), `url`, `price`, `int`, `float`, `bool`; `?` when it can be null; `one_of`; `rows`.
  Prices and dates arrive **formatted**, as texts: formatting is the back's work. `price?` is null when there is nothing to
  pay: the examples must show both in the same state, or the page ends up with a lonely "+".
- `elsewhere` is every other place where the data shows up again, from the journey of step 1: cart, mini cart, checkout,
  emails, account, admin, PDF. Say what it shows there, and who writes it: Magento, the back or the front. `{}` when it stays in this block.
- `actions`: what the customer sends. `"by": "magento"` when a form of Magento carries it (add to cart, checkout): there is
  no address of ours, but the server refuses all the same. `{}` when the customer sends nothing.
- `errors`: each reason to refuse, with the message the customer reads. The front puts these in `i18n/`, the back throws the same text.
- `data` is what is displayed, not what is stored. **It is public**: whoever sees the page can read all of it.
- `states`, `errors` and `examples` are where late fixes come from. Think of: nothing yet, in progress, refused,
  expired, not allowed, the longest text, accents, no image, no row, many rows. The script refuses a contract
  whose examples leave out a state, a null, a free price, a longest text, an empty list or a list of several rows.
  The fields of a row count too.

**Show the contract in plain words and wait for the user's agreement**, with what you decided for them.

## 3. Generate what both sides start from

```bash
python3 <this skill's folder>/contract.py <contract.json> --root <magento root>
```

- In the module: `ViewModel/<View>Interface.php`, the tests of the contract in `Test/Unit/`, all red.
- `<Module>Preview`: fake view models and actions that answer with the examples. Its page
  `/<vendor>-<module>-preview/sheet?view=<view>` shows every example at several widths, in the real theme.

The preview needs an installed module and developer mode. Ask before you run `module:enable` and `setup:upgrade`,
and name the two modules: `module:enable --all` would turn on what the project turned off.
**Never commit the preview**, nor its line in `app/etc/config.php`: in production, every page that uses the view model would answer 404.

## 4. Share out the work

| | Back | Front |
|---|---|---|
| Follows | `archmage-build` skill, "With a contract" | `archmage-front` skill |
| Writes | everything but the next column | `view/frontend/`, `i18n/` with every message of the contract |
| Proves with | the tests of the contract, green | the preview sheet, one capture per theme |
| May run | unit tests, `php -l` | `cache:flush`, the theme's CSS build |

- **In a row, by you**, when one side is small: a few getters, or a back that the generator writes whole.
  Two agents then cost more than they save.
- **In parallel**, when both sides have real work: start the agents `archmage-build` and `archmage-front` in one
  message. Give each the contract's path, the need in the user's words, its own column of the table, and how to run PHP here.
- During that time the back runs no `bin/magento`: a compilation breaks the front's page.
- **Nobody changes the contract alone.** The one who is blocked stops and reports it. You decide, change the
  contract, run the script again (it keeps the tests already filled in), and tell the other side.

## 5. Put together

1. Bind each interface to its real class: a `<preference>` in the module's `etc/frontend/di.xml`, if the back has not.
2. Remove the preview: disable `<Vendor>_<Module>Preview`, then `contract.py --clean <Vendor_Module> --root ...`.
3. `setup:upgrade`, `setup:di:compile`, then go through the whole journey **in the real pages**, at phone width
   too, once for real: type, add to the cart, order. Look at each place of `elsewhere`, in each theme, with the longest text of the examples. The fake data hides the wrong place and the wrong customer.
4. All the tests, then the `archmage` skill on the edited files.
5. Report: what was built, the contract, **what had to be redone in this step and what the contract should have
   said to avoid it**, the new CSS and why, what was not checked.
6. Offer `archmage-refine`.
