---
processor: HardWrittenSQL
rules: magento.code.hard-written-sql-select, magento.code.hard-written-sql-insert, magento.code.hard-written-sql-update, magento.code.hard-written-sql-delete, magento.code.hard-written-sql-join
file_type: php
security: true
sponsors_fixer: no
---

# HardWrittenSQL

## When this fires
Raw SQL in PHP — `$connection->query("SELECT … FROM …")`,
`$connection->query("INSERT INTO …")`, etc. Multiple sub-rules
(`-select`, `-insert`, `-update`, `-delete`, `-join`).

This is also a **security finding** when a value is concatenated into the
query: raw SQL is the dominant source of SQL injection in Magento extensions.
A query built only from constants and `getTableName()` results is not
injectable today, but the next maintainer adding a `WHERE name = '$input'` is
one keystroke away from a CVE.

## How to confirm

### Read the query before choosing the fix
EasyAudit matches the SQL text. Since 2.2.0 it grades a `SELECT` by what the
statement is built from: medium, with "built only from constants and table
names" in the message, when no variable takes part other than
`getTableName()`, `getTable()` or `getMainTable()` calls; high otherwise.
`INSERT`, `UPDATE`, `DELETE` and `JOIN` findings are not graded, and neither
is anything on 2.1.0 or older. The grading reads the text up to the next `;`:
a query assembled over several statements is not followed. Check it yourself
and decide which problem you have:

- **A value is concatenated or interpolated** (a variable, request data, a
  method result other than `getTableName()`): this is an injection risk. Fix
  it first, with bound parameters.
- **Only constants and `getTableName()` results** (often inside a
  `Zend_Db_Expr` subquery): not injectable. Say so, and look at the cost
  instead: a derived table or subquery over a whole table, run on every page
  load, is a performance problem that the rule's severity does not express.
  Rewriting it with the query builder does not fix that; the query itself has
  to change (filter earlier, join instead of subquery, precompute).

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding, replace with the appropriate Magento abstraction:

### SELECT / JOIN
Use the `Select` builder or a Collection:
```php
$select = $connection->select()
    ->from(['p' => $resource->getTableName('catalog_product_entity')])
    ->joinLeft(['s' => $resource->getTableName('cataloginventory_stock_item')],
               'p.entity_id = s.product_id', ['qty'])
    ->where('p.type_id = ?', 'simple');
$rows = $connection->fetchAll($select);
```

### INSERT
```php
$connection->insert(
    $resource->getTableName('vendor_table'),
    ['column' => $value]
);
```
or, preferably, the repository's `save()`.

### UPDATE
```php
$connection->update(
    $resource->getTableName('vendor_table'),
    ['column' => $value],
    ['id = ?' => $id]
);
```

### DELETE
```php
$connection->delete(
    $resource->getTableName('vendor_table'),
    ['id = ?' => $id]
);
```

## Integrity check
- Assert the **compiled SQL string** matches the original query, not the query
  *result* — there is no seeded database in the test harness, so a result-level
  assertion is not executable (an AI told to write one will either skip it
  silently or fabricate a passing test). Build the `Select`, then compare its
  assembled SQL:
  ```php
  // Magento\Framework\DB\Select implements __toString() / assemble()
  $this->assertSame(
      'SELECT `p`.* FROM `catalog_product_entity` AS `p` WHERE (p.type_id = \'simple\')',
      $select->assemble()              // or (string) $select
  );
  ```
  This is deterministic and needs no connection. Confirm bound values render
  through `?` placeholders — never string-interpolated into the SQL.
- If you can run against a real DB (integration tier, not the unit harness),
  additionally assert the row set is unchanged. Otherwise the compiled-string
  check is the contract.
- For setup/migration code: **stop and ask the user before applying** —
  schema-touching SQL can break installations.
- Re-run the check to confirm cleared.

## Safety
- This rule carries a security flag (`security: true` in the processor's
  impact metrics).
- Never replace raw SQL with string-interpolated builder calls
  (`->where("col = '$value'")`). Always use bound parameters
  (`->where('col = ?', $value)`).
