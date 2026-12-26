<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <type name="Magento\Webapi\Controller\Rest\InputParamsResolver">
        <plugin name="%%{route}_check_api_request" type="%%{ns}\Plugin\CheckApiRequest"/>
    </type>
</config>
