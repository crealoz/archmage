<?php
declare(strict_types=1);

namespace %%{ns}\Plugin;

use Magento\Framework\Exception\LocalizedException;
use Magento\Framework\Message\ManagerInterface;
use Magento\Sales\Model\AdminOrder\Create;
use Magento\Sales\Model\Order;
use %%{ns}\Api\OrderAssignmentInterface;

class Keep%%{Entity}OnOrderEdit
{
    /**
     * @param OrderAssignmentInterface $orderAssignment
     * @param ManagerInterface $messageManager
     */
    public function __construct(
        private readonly OrderAssignmentInterface $orderAssignment,
        private readonly ManagerInterface $messageManager
    ) {
    }

    /**
     * Editing an order cancels it and creates a new one: carry the value over. A reorder starts without it.
     *
     * @param Create $subject
     * @param Order $result
     * @return Order
     */
    public function afterCreateOrder(Create $subject, Order $result): Order
    {
        // The session holds an order when it is edited, not when it is created or reordered.
        $%%{pkVar} = (int)$subject->getSession()->getOrder()->getData('%%{pk}');
        if ($%%{pkVar}) {
            try {
                $this->orderAssignment->assign((int)$result->getId(), $%%{pkVar});
            } catch (LocalizedException $e) {
                // The new order exists: warn, do not fail.
                $this->messageManager->addWarningMessage(
                    __('%1 was not kept on the new order: %2', __('%%{labelPhp}'), $e->getMessage())
                );
            }
        }
        return $result;
    }
}
