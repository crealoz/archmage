<?php
declare(strict_types=1);

namespace %%{ns}\Api;

/**
 * @api
 */
interface OrderAssignmentInterface
{
    /**
     * Assign to one order
     *
     * @param int $orderId
     * @param int $%%{pkVar}
     * @return bool
     * @throws \Magento\Framework\Exception\NoSuchEntityException
     * @throws \Magento\Framework\Exception\LocalizedException
     */
    public function assign(int $orderId, int $%%{pkVar}): bool;

    /**
     * Remove from one order; nothing to remove is not an error
     *
     * @param int $orderId
     * @return bool
     * @throws \Magento\Framework\Exception\NoSuchEntityException
     */
    public function remove(int $orderId): bool;

    /**
     * Assign to several orders, or remove with null
     *
     * @param int[] $orderIds
     * @param int|null $%%{pkVar}
     * @return int number of orders in the request
     * @throws \Magento\Framework\Exception\NoSuchEntityException
     * @throws \Magento\Framework\Exception\LocalizedException
     */
    public function assignMany(array $orderIds, ?int $%%{pkVar} = null): int;
}
