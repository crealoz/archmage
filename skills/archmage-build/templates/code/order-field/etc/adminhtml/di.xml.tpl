<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <type name="Magento\Sales\Model\AdminOrder\Create">
        <plugin name="%%{route}_keep_on_order_edit" type="%%{ns}\Plugin\Keep%%{Entity}OnOrderEdit"/>
    </type>
    <type name="Magento\Sales\Model\ResourceModel\Order\Grid\Collection">
        <plugin name="%%{route}_order_filter" type="%%{ns}\Plugin\Order%%{Entity}Filter"/>
    </type>
</config>
