<?php
declare(strict_types=1);

namespace %%{ns}\Model;

use Magento\Framework\App\ResourceConnection;
%%[active
use Magento\Framework\Exception\LocalizedException;
%%]active
use Magento\Framework\Exception\NoSuchEntityException;
use %%{ns}\Api\OrderAssignmentInterface;
use %%{ns}\Api\%%{Entity}RepositoryInterface;

class OrderAssignment implements OrderAssignmentInterface
{
    /**
     * @param ResourceConnection $resourceConnection
     * @param %%{Entity}RepositoryInterface $%%{entityVar}Repository
     */
    public function __construct(
        private readonly ResourceConnection $resourceConnection,
        private readonly %%{Entity}RepositoryInterface $%%{entityVar}Repository
    ) {
    }

    /**
     * @inheritDoc
     */
    public function assign(int $orderId, int $%%{pkVar}): bool
    {
        $this->checkOrder($orderId);
        $this->assignMany([$orderId], $%%{pkVar});
        return true;
    }

    /**
     * @inheritDoc
     */
    public function remove(int $orderId): bool
    {
        $this->checkOrder($orderId);
        $this->assignMany([$orderId]);
        return true;
    }

    /**
     * @inheritDoc
     */
    public function assignMany(array $orderIds, ?int $%%{pkVar} = null): int
    {
        if (!$orderIds) {
            return 0;
        }
        if ($%%{pkVar} !== null) {
%%[active
            $active = $this->%%{entityVar}Repository->getById($%%{pkVar})->getIsActive();
            if (!$active && $this->isNewFor($orderIds, $%%{pkVar})) {
                throw new LocalizedException(__('"%1" is not active.', __('%%{labelPhp}')));
            }
%%]active
%%[always
            $this->%%{entityVar}Repository->getById($%%{pkVar});
%%]always
        }
        $connection = $this->resourceConnection->getConnection('sales');
        $connection->beginTransaction();
        try {
            foreach (['sales_order', 'sales_order_grid'] as $table) {
                $connection->update(
                    $this->resourceConnection->getTableName($table),
                    ['%%{pk}' => $%%{pkVar}],
                    ['entity_id IN (?)' => $orderIds]
                );
            }
            $connection->commit();
        } catch (\Exception $e) {
            $connection->rollBack();
            throw $e;
        }
        return count($orderIds);
    }
%%[active

    /**
     * Does one of these orders not have this value yet? Sending back a value that was deactivated since is allowed
     *
     * @param int[] $orderIds
     * @param int $%%{pkVar}
     * @return bool
     */
    private function isNewFor(array $orderIds, int $%%{pkVar}): bool
    {
        $connection = $this->resourceConnection->getConnection('sales');
        $select = $connection->select()
            ->from($this->resourceConnection->getTableName('sales_order'), ['entity_id'])
            ->where('entity_id IN (?)', $orderIds)
            ->where('%%{pk} IS NULL OR %%{pk} != ?', $%%{pkVar})
            ->limit(1);
        return (bool)$connection->fetchOne($select);
    }
%%]active

    /**
     * An UPDATE on an unknown order would succeed
     *
     * @param int $orderId
     * @return void
     * @throws NoSuchEntityException
     */
    private function checkOrder(int $orderId): void
    {
        $connection = $this->resourceConnection->getConnection('sales');
        $select = $connection->select()
            ->from($this->resourceConnection->getTableName('sales_order'), ['entity_id'])
            ->where('entity_id = ?', $orderId);
        if (!$connection->fetchOne($select)) {
            throw NoSuchEntityException::singleField('orderId', $orderId);
        }
    }
}
