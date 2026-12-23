<?php
declare(strict_types=1);

namespace %%{ns}\Plugin;

use Magento\Sales\Api\Data\OrderExtensionFactory;
use Magento\Sales\Api\Data\OrderInterface;
use Magento\Sales\Api\Data\OrderSearchResultInterface;
use Magento\Sales\Api\OrderRepositoryInterface;

class Order%%{Entity}Attribute
{
    /**
     * @param OrderExtensionFactory $extensionFactory
     */
    public function __construct(
        private readonly OrderExtensionFactory $extensionFactory
    ) {
    }

    /**
     * Fill the extension attribute of one order
     *
     * @param OrderRepositoryInterface $subject
     * @param OrderInterface $order
     * @return OrderInterface
     * @SuppressWarnings(PHPMD.UnusedFormalParameter)
     */
    public function afterGet(OrderRepositoryInterface $subject, OrderInterface $order): OrderInterface
    {
        return $this->fill($order);
    }

    /**
     * Fill the extension attribute of a list
     *
     * @param OrderRepositoryInterface $subject
     * @param OrderSearchResultInterface $result
     * @return OrderSearchResultInterface
     * @SuppressWarnings(PHPMD.UnusedFormalParameter)
     */
    public function afterGetList(
        OrderRepositoryInterface $subject,
        OrderSearchResultInterface $result
    ): OrderSearchResultInterface {
        foreach ($result->getItems() as $order) {
            $this->fill($order);
        }
        return $result;
    }

    /**
     * Copy the column to the extension attribute
     *
     * @param OrderInterface $order
     * @return OrderInterface
     */
    private function fill(OrderInterface $order): OrderInterface
    {
        $value = $order->getData('%%{pk}');
        $attributes = $order->getExtensionAttributes() ?: $this->extensionFactory->create();
        $attributes->set%%{Pk}($value === null ? null : (int)$value);
        $order->setExtensionAttributes($attributes);
        return $order;
    }
}
