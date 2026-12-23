---
name: archmage-build
description: Use when the user asks for a new Magento 2 / Adobe Commerce / Mage-OS feature that needs an entity managed in the admin (table, grid, form, ACL, menu, REST API) or a field on the order (order page, order grid column, mass action). Turns the business need into a short spec, then into a module. Not for checking or fixing existing code: that is the archmage skill.
---

# Archmage Build

Turn a business need into a working Magento 2 module. Decide first, write
second: most of the files are conventions, only a few carry the business rule.

## Method

1. **Settle the business questions.** Ask only those the request leaves open:
   - Is the thing a new entity, or something Magento already has (admin user,
     customer, source)?
   - Which fields, which are required, which are unique?
   - One per order or several? What happens to orders when it is deleted?
   - Who may see it, edit it, delete it, assign it?
2. **Write the spec** (see below) and show it. It is short on purpose: the user can
   check it, they cannot check fifty files.
3. **Read the tests** if some were provided. They are the contract: never edit
   them to make them pass.
4. **Generate**. Keep the spec in a temporary folder, not in the module:

   ```bash
   python3 <this skill's folder>/generate.py <spec.json> --root <magento root>
   ```

   It writes nothing if the spec is wrong or if a file already exists. Add
   `--dry-run` to list the files first. New module only: to extend an existing
   one, generate elsewhere and copy what is missing by hand.
5. **Write by hand only what the spec cannot say**: a business rule, a field type
   it does not know, a name the user imposed. Do not re-read or rewrite the
   generated files otherwise. The sections below say how the parts fit together.
6. **Check**: the tests, then the `archmage` skill. If the user has a working
   install and agrees, `setup:upgrade` and `setup:di:compile`.
7. **Offer the review**: the `archmage-refine` skill compares the result with the
   need and proposes improvements. Do not start it without the user's agreement.

Without Python 3, write the files by hand from the sections below.

## Spec

```json
{
  "vendor": "Acme",
  "module": "Delivery",
  "entity": {
    "name": "delivery_slot",
    "label": "Delivery slot",
    "label_plural": "Delivery slots",
    "fields": [
      {"name": "title", "type": "text", "label": "Title", "required": true, "unique": true},
      {"name": "contact", "type": "email", "label": "Contact"},
      {"name": "is_active", "type": "bool", "label": "Active", "default": true}
    ]
  },
  "order_field": true
}
```

- `entity` always gives: table, models, repository, grid, form, ACL, menu, REST.
- `order_field: true` adds: one value per order, on the order page, in the order
  grid (column, filter, mass action), in the API, with its own permission.
- Types: `text`, `textarea`, `email`, `bool`, `int`, `decimal`. The first field is
  the title: a required `text`. `default` is for `bool` only.
- A `bool` named `is_active` has a meaning: an inactive entity cannot be assigned.
- Optional in `entity`: `api_path` (default `delivery-slots`), `menu_parent`. The ACL
  parents are known for the menus Sales > Operations, Content > Elements, Catalog > Inventory, Customers,
  Marketing > User Content and Stores > Attributes (ids in `MENU_ACL`, `generate.py`). With another menu,
  move the entity in `etc/acl.xml` under that menu's resource; for a menu that is not Magento's, also
  add its package to `composer.json`.

Names it derives, for the example: table and UI component prefix
`acme_delivery_slot`, key `delivery_slot_id`, route id and front name `acme_delivery`,
ACL `Acme_Delivery::delivery_slot`, `..._save`, `..._delete`, `Acme_Delivery::order_assign`,
service `Api\OrderAssignmentInterface`, mass action `assign_delivery_slot`.

## Names that must agree

A wrong name here gives an empty grid or a 404, with no error at build time.

| Declared in | Must match |
|---|---|
| `<dataSource name="X">` of a listing | the `X` item of `collections` in `CollectionFactory` (`etc/di.xml`), and `provider`/`dep` in the listing |
| `<dataProvider class="C">` of a form | an existing class; its keys are the entity ids |
| `<uiComponent name="X"/>` in a layout | `view/adminhtml/ui_component/X.xml` |
| layout file name | `<route id>_<controller>_<action>.xml`, lower case. Route **id**, not front name |
| `action` in `menu.xml`, `<url path>`, `getUrl()` | `<frontName>/<controller folder>/<action class>`; `new` is the class `NewAction` |
| `ADMIN_RESOURCE`, `resource` in `menu.xml` and `webapi.xml`, `<aclResource>` | an id in `etc/acl.xml` |
| `<service class method>` in `webapi.xml` | an interface method with full PHPDoc types, and a `<preference>` |

## Entity

- `etc/db_schema.xml` with `db_schema_whitelist.json`; primary key
  `int unsigned identity`.
- `Api/Data/<E>Interface` (constants and typed accessors), `Api/<E>RepositoryInterface`,
  `Api/Data/<E>SearchResultsInterface`. REST reads types from PHPDoc: write
  `@param`, `@return`, fully qualified.
- `Model/<E>`, `Model/ResourceModel/<E>`, `Model/ResourceModel/<E>/Collection`,
  `Model/<E>Repository`. Validation lives in the repository, so that the form
  and the API share it.
- `etc/di.xml`: a preference for each interface. The search results one needs its
  own class, extending `SearchResults`, as soon as `getList` has a return type.

## Admin

- `etc/adminhtml/routes.xml` (router `admin`), `etc/adminhtml/menu.xml`, `etc/acl.xml`
  under the same parents as the menu entry, or a restricted role never sees it.
  Separate resources for view, save and delete; hide the buttons and actions they forbid.
- Controllers extend `Magento\Backend\App\Action`, declare `ADMIN_RESOURCE`, and implement
  `HttpGetActionInterface` or `HttpPostActionInterface`. Anything that writes is POST.
- Grid: a listing on a `SearchResult` virtual type (`mainTable`, `resourceModel`).
- Form: `<dataScope>data</dataScope>`, one fieldset, a data provider extending
  `AbstractDataProvider`, save and back buttons, delete by POST. Fields arrive flat in the request.
- On a failed save: message, `DataPersistorInterface`, back to the form with the
  input kept.

## REST contract

- The service interface is the contract. Magento itself ignores unknown parameters and
  converts wrong types, so a typing error changes data and answers 200. `Plugin\CheckApiRequest`
  refuses with a 400, on the routes of this module only: unknown field, wrong type, field
  sent twice, body on GET or DELETE, id in the body that is not the one in the URL.
- It reads the interfaces: a service method or setter you add is covered if it is typed.
- Never give "absent" or `null` a meaning in a service method. Two intentions, two methods:
  `assign` on PUT, `remove` on DELETE.
- Not covered: SOAP and the bulk API (`/async/bulk/`), which do not go through that class.

## Field on the order

- Columns on **both** `sales_order` and `sales_order_grid`, same type as the
  referenced key, nullable, foreign key `SET NULL`.
- Magento rebuilds the grid row when an order is saved: add the column to the
  `columns` argument of the virtual type `Magento\Sales\Model\ResourceModel\Order\Grid`,
  or the value is lost.
- Assignment goes through one service used by the page, the mass action and the
  API. It updates both tables in one transaction and never saves the order model.
- Order page: a block in the `order_additional_info` container of
  `sales_order_view.xml`, with a view model and a POST form with the form key.
- Editing an order in the admin cancels it and creates a new one: a plugin on
  `Magento\Sales\Model\AdminOrder\Create::createOrder` carries the value over.
- Grid column: extend `view/adminhtml/ui_component/sales_order_grid.xml`, a
  `select` column with an option source. A `select` filter only does equality: "None"
  is an option turned into `IS NULL` by a plugin on the grid collection.
- Mass action: same file, sub-actions built by a class extending
  `Magento\Ui\Component\Action`, hidden without the permission. The
  controller takes the selection from `Magento\Ui\Component\MassAction\Filter`.
- API: extension attribute on `Magento\Sales\Api\Data\OrderInterface`, filled by a plugin on
  `OrderRepositoryInterface` (`afterGet`, `afterGetList`).

## Done means

Tests green, the `archmage` check clean or explained, and a short report: what was
built, what was decided without the user, which `bin/magento` commands to run.
