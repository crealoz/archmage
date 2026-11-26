---
processor: PaymentInterfaceUseAudit
rules: extensionOfAbstractMethod
file_type: php
sponsors_fixer: no
---

# PaymentInterfaceUseAudit

## When this fires
A payment method class `extends \Magento\Payment\Model\Method\AbstractMethod`.
That class is **deprecated since Magento 2.3** in favour of the adapter pattern.
Continuing to extend it ties the module to a removal-scheduled API.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). This is a real
refactor — surface the cost to the user before starting.

### Migration outline (per payment method)
1. **Stop extending `AbstractMethod`.** The new pattern uses
   `\Magento\Payment\Model\Method\Adapter`, configured entirely via DI.
2. **Declare the method in `etc/payment.xml`**:
   ```xml
   <payment>
     <groups>
       <group id="vendor"><label>Vendor Payments</label></group>
     </groups>
     <methods>
       <method name="vendor_method"><allow_multiple_address>1</allow_multiple_address></method>
     </methods>
   </payment>
   ```
3. **Wire the Adapter in `etc/di.xml`**:
   ```xml
   <virtualType name="VendorMethodFacade" type="Magento\Payment\Model\Method\Adapter">
     <arguments>
       <argument name="code" xsi:type="const">…::CODE</argument>
       <argument name="formBlockType" xsi:type="string">Vendor\Module\Block\Form\…</argument>
       <argument name="infoBlockType" xsi:type="string">Vendor\Module\Block\Info\…</argument>
       <argument name="valueHandlerPool" xsi:type="object">VendorValueHandlerPool</argument>
       <argument name="commandPool" xsi:type="object">VendorCommandPool</argument>
       …
     </arguments>
   </virtualType>
   ```
4. **Define ValueHandler and Command pools** (one virtualType each) and the
   underlying handler/command classes implementing
   `\Magento\Payment\Gateway\Config\ValueHandlerInterface` and
   `\Magento\Payment\Gateway\CommandInterface` respectively.
5. **Migrate logic from `AbstractMethod` overrides** (capture, refund, etc.)
   into the matching Command classes.

## Integrity check
- Place a real test order with the payment method in admin.
- Place a real test order in the storefront with the method.
- Test refund / void flows from the order grid.
- Run `vendor/bin/phpunit` covering the payment classes (write tests if
  missing).
