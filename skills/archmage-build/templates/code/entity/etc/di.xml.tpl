<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <preference for="%%{ns}\Api\Data\%%{Entity}Interface" type="%%{ns}\Model\%%{Entity}"/>
    <preference for="%%{ns}\Api\Data\%%{Entity}SearchResultsInterface" type="%%{ns}\Model\%%{Entity}SearchResults"/>
    <preference for="%%{ns}\Api\%%{Entity}RepositoryInterface" type="%%{ns}\Model\%%{Entity}Repository"/>
%%[order
    <preference for="%%{ns}\Api\OrderAssignmentInterface" type="%%{ns}\Model\OrderAssignment"/>
%%]order

    <virtualType name="%%{ns}\Model\ResourceModel\%%{Entity}\Grid\Collection"
                 type="Magento\Framework\View\Element\UiComponent\DataProvider\SearchResult">
        <arguments>
            <argument name="mainTable" xsi:type="string">%%{table}</argument>
            <argument name="resourceModel" xsi:type="string">%%{ns}\Model\ResourceModel\%%{Entity}</argument>
        </arguments>
    </virtualType>
    <type name="Magento\Framework\View\Element\UiComponent\DataProvider\CollectionFactory">
        <arguments>
            <argument name="collections" xsi:type="array">
                <item name="%%{component}_listing_data_source" xsi:type="string">%%{ns}\Model\ResourceModel\%%{Entity}\Grid\Collection</item>
            </argument>
        </arguments>
    </type>
%%[order

    <!-- Magento rebuilds the grid row on every order save: without this the value is lost. -->
    <virtualType name="Magento\Sales\Model\ResourceModel\Order\Grid" type="Magento\Sales\Model\ResourceModel\Grid">
        <arguments>
            <argument name="columns" xsi:type="array">
                <item name="%%{pk}" xsi:type="string">sales_order.%%{pk}</item>
            </argument>
        </arguments>
    </virtualType>
    <type name="Magento\Sales\Api\OrderRepositoryInterface">
        <plugin name="%%{component}_order_attribute" type="%%{ns}\Plugin\Order%%{Entity}Attribute"/>
    </type>
%%]order
</config>
