<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:module:Magento_Backend:etc/menu.xsd">
    <menu>
        <add id="%%{module}::%%{entity}" title="%%{labelsXml}" translate="title" module="%%{module}" sortOrder="100"
             parent="%%{menuParent}" action="%%{route}/%%{entityUrl}/index" resource="%%{module}::%%{entity}"/>
    </menu>
</config>
