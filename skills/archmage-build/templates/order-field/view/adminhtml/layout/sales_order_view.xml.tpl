<?xml version="1.0"?>
<page xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:View/Layout/etc/page_configuration.xsd">
    <body>
        <referenceContainer name="order_additional_info">
            <block class="Magento\Backend\Block\Template" name="%%{component}_order_assign"
                   template="%%{module}::order/assign.phtml">
                <arguments>
                    <argument name="view_model" xsi:type="object">%%{ns}\ViewModel\Order%%{Entity}</argument>
                </arguments>
            </block>
        </referenceContainer>
    </body>
</page>
