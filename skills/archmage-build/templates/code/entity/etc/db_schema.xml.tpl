<?xml version="1.0"?>
<schema xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:Setup/Declaration/Schema/etc/schema.xsd">
    <table name="%%{table}" resource="default" engine="innodb" comment="%%{Entity}">
        <column xsi:type="int" name="%%{pk}" unsigned="true" nullable="false" identity="true" comment="ID"/>
%%{schemaColumns}
        <column xsi:type="timestamp" name="created_at" nullable="false" default="CURRENT_TIMESTAMP" on_update="false" comment="Created At"/>
        <column xsi:type="timestamp" name="updated_at" nullable="false" default="CURRENT_TIMESTAMP" on_update="true" comment="Updated At"/>
        <constraint xsi:type="primary" referenceId="PRIMARY">
            <column name="%%{pk}"/>
        </constraint>%%{schemaUnique}
    </table>
%%[order
    <table name="sales_order" resource="sales">
        <column xsi:type="int" name="%%{pk}" unsigned="true" nullable="true" comment="%%{Entity}"/>
        <constraint xsi:type="foreign" referenceId="SALES_ORDER_%%{PK}" table="sales_order" column="%%{pk}"
                    referenceTable="%%{table}" referenceColumn="%%{pk}" onDelete="SET NULL"/>
    </table>
    <table name="sales_order_grid" resource="sales">
        <column xsi:type="int" name="%%{pk}" unsigned="true" nullable="true" comment="%%{Entity}"/>
        <constraint xsi:type="foreign" referenceId="SALES_ORDER_GRID_%%{PK}" table="sales_order_grid" column="%%{pk}"
                    referenceTable="%%{table}" referenceColumn="%%{pk}" onDelete="SET NULL"/>
    </table>
%%]order
</schema>
