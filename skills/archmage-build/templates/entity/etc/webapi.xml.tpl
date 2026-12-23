<?xml version="1.0"?>
<routes xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:module:Magento_Webapi:etc/webapi.xsd">
    <route url="/V1/%%{apiPath}/search" method="GET">
        <service class="%%{ns}\Api\%%{Entity}RepositoryInterface" method="getList"/>
        <resources>
            <resource ref="%%{module}::%%{entity}"/>
        </resources>
    </route>
    <route url="/V1/%%{apiPath}/:%%{pkVar}" method="GET">
        <service class="%%{ns}\Api\%%{Entity}RepositoryInterface" method="getById"/>
        <resources>
            <resource ref="%%{module}::%%{entity}"/>
        </resources>
    </route>
    <route url="/V1/%%{apiPath}" method="POST">
        <service class="%%{ns}\Api\%%{Entity}RepositoryInterface" method="save"/>
        <resources>
            <resource ref="%%{module}::%%{entity}_save"/>
        </resources>
    </route>
    <route url="/V1/%%{apiPath}/:%%{pkVar}" method="PUT">
        <service class="%%{ns}\Api\%%{Entity}RepositoryInterface" method="save"/>
        <resources>
            <resource ref="%%{module}::%%{entity}_save"/>
        </resources>
    </route>
    <route url="/V1/%%{apiPath}/:%%{pkVar}" method="DELETE">
        <service class="%%{ns}\Api\%%{Entity}RepositoryInterface" method="deleteById"/>
        <resources>
            <resource ref="%%{module}::%%{entity}_delete"/>
        </resources>
    </route>
%%[order
    <route url="/V1/orders/:orderId/%%{entityPath}" method="PUT">
        <service class="%%{ns}\Api\OrderAssignmentInterface" method="assign"/>
        <resources>
            <resource ref="%%{module}::order_assign"/>
        </resources>
    </route>
    <route url="/V1/orders/:orderId/%%{entityPath}" method="DELETE">
        <service class="%%{ns}\Api\OrderAssignmentInterface" method="remove"/>
        <resources>
            <resource ref="%%{module}::order_assign"/>
        </resources>
    </route>
%%]order
</routes>
