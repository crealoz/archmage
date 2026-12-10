---
processor: MissingForeignKey
rules: missingForeignKey
file_type: xml
sponsors_fixer: no
---

# MissingForeignKey

## When this fires
A `db_schema.xml` table has an integer column named `*_id` that is neither
the table's own identifier nor covered by a `<constraint xsi:type="foreign">`.
Without a foreign key, deleting the referenced row leaves orphans: the table
grows with rows that point at nothing. The finding is low. Added to EasyAudit
after 2.1.0.

Not reported: an `identity="true"` column, the sole column of the primary key,
and names that usually hold an outside identifier (`increment_id`,
`external_id`, `transaction_id`, `txn_id`, `request_id`, `session_id`,
`message_id`, `correlation_id`, `tracking_id`, `remote_id`).

## How to confirm
EasyAudit goes by the name and the type of the column. It does not know what
the column points at.

1. Find the table the column refers to: the name usually says it
   (`customer_id` → `customer_entity.entity_id`, `store_id` → `store.store_id`,
   `product_id` → `catalog_product_entity.entity_id`). Open the code that
   writes the column when the name is not enough.
2. The value comes from another system (an ERP, a payment provider, a carrier):
   there is nothing to reference. False positive; say what the column holds.
3. The column refers to several tables depending on another column (an
   `entity_id` next to an `entity_type`): a foreign key cannot express it. Leave
   it and say so.
4. The referenced table lives in another database (split database, a sales or
   checkout table on Adobe Commerce): a foreign key across them is not
   possible. Leave it and say so.
5. Otherwise the finding is real.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). **Adding a
foreign key is a schema change: ask before doing it.** It fails at
`setup:upgrade` if orphan rows already exist, and `onDelete="CASCADE"` deletes
data when the parent row goes.

1. Open the referenced table's `db_schema.xml` and copy the definition of the
   referenced column. The two columns must have the same type, `unsigned` and
   `padding`.
2. Choose `onDelete` with the user:
   - `CASCADE`: the row has no meaning without its parent (a line of a list).
   - `SET NULL`: the row keeps its value as history; the column must be
     `nullable="true"`.
   - `NO ACTION`: deleting the parent must be refused while rows exist.
3. Add the constraint inside the `<table>`:
   ```xml
   <constraint xsi:type="foreign" referenceId="VENDOR_TABLE_CUSTOMER_ID_CUSTOMER_ENTITY_ENTITY_ID"
               table="vendor_table" column="customer_id"
               referenceTable="customer_entity" referenceColumn="entity_id"
               onDelete="CASCADE"/>
   ```
4. Give the user the query that counts the existing orphans, to run before
   deploying:
   ```sql
   SELECT COUNT(*) FROM vendor_table t
   LEFT JOIN customer_entity p ON p.entity_id = t.customer_id
   WHERE t.customer_id IS NOT NULL AND p.entity_id IS NULL;
   ```
   If it is not zero, the orphans must be deleted or set to NULL first, in a
   data patch the user agrees to.
5. Add the module of the referenced table to `<sequence>` in `module.xml`.

## Integrity check
- Re-run the check to confirm the finding cleared.
- Check the XML is well-formed.
- On the target Magento install, the user runs:
  ```
  bin/magento setup:db-declaration:generate-whitelist --module-name=Vendor_Module
  bin/magento setup:upgrade --dry-run=1
  ```
  and reads the generated SQL before applying it.
