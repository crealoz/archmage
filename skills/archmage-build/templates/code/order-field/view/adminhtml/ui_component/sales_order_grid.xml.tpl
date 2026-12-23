<?xml version="1.0"?>
<listing xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:module:Magento_Ui:etc/ui_configuration.xsd">
    <listingToolbar name="listing_top">
        <massaction name="listing_massaction">
            <action name="assign_%%{entity}" class="%%{ns}\Ui\Component\MassAction\Assign%%{Entity}">
                <settings>
                    <type>assign_%%{entity}</type>
                    <label translate="true">Assign: %%{labelXml}</label>
                </settings>
            </action>
        </massaction>
    </listingToolbar>
    <columns name="sales_order_columns">
        <column name="%%{pk}" component="Magento_Ui/js/grid/columns/select">
            <settings>
                <options class="%%{ns}\Model\Source\%%{Entity}Options"/>
                <filter>select</filter>
                <dataType>select</dataType>
                <label translate="true">%%{labelXml}</label>
            </settings>
        </column>
    </columns>
</listing>
