<?xml version="1.0"?>
<listing xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:module:Magento_Ui:etc/ui_configuration.xsd">
    <argument name="data" xsi:type="array">
        <item name="js_config" xsi:type="array">
            <item name="provider" xsi:type="string">%%{component}_listing.%%{component}_listing_data_source</item>
        </item>
    </argument>
    <settings>
        <buttons>
            <button name="add">
                <url path="%%{route}/%%{entityUrl}/new"/>
                <class>primary</class>
                <aclResource>%%{module}::%%{entity}_save</aclResource>
                <label translate="true">Add</label>
            </button>
        </buttons>
        <spinner>%%{component}_columns</spinner>
        <deps>
            <dep>%%{component}_listing.%%{component}_listing_data_source</dep>
        </deps>
    </settings>
    <dataSource name="%%{component}_listing_data_source" component="Magento_Ui/js/grid/provider">
        <settings>
            <storageConfig>
                <param name="indexField" xsi:type="string">%%{pk}</param>
            </storageConfig>
            <updateUrl path="mui/index/render"/>
        </settings>
        <aclResource>%%{module}::%%{entity}</aclResource>
        <dataProvider class="Magento\Framework\View\Element\UiComponent\DataProvider\DataProvider" name="%%{component}_listing_data_source">
            <settings>
                <requestFieldName>id</requestFieldName>
                <primaryFieldName>%%{pk}</primaryFieldName>
            </settings>
        </dataProvider>
    </dataSource>
    <listingToolbar name="listing_top">
        <settings>
            <sticky>true</sticky>
        </settings>
        <bookmark name="bookmarks"/>
        <columnsControls name="columns_controls"/>
        <filters name="listing_filters"/>
        <paging name="listing_paging"/>
    </listingToolbar>
    <columns name="%%{component}_columns">
        <column name="%%{pk}">
            <settings>
                <filter>textRange</filter>
                <label translate="true">ID</label>
                <sorting>asc</sorting>
            </settings>
        </column>
%%{gridColumns}
        <column name="updated_at" class="Magento\Ui\Component\Listing\Columns\Date" component="Magento_Ui/js/grid/columns/date">
            <settings>
                <filter>dateRange</filter>
                <dataType>date</dataType>
                <label translate="true">Modified</label>
            </settings>
        </column>
        <actionsColumn name="actions" class="%%{ns}\Ui\Component\Listing\Column\%%{Entity}Actions">
            <settings>
                <indexField>%%{pk}</indexField>
            </settings>
        </actionsColumn>
    </columns>
</listing>
