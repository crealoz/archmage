<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\Order;

use %%{ns}\Api\OrderAssignmentInterface;
use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\Exception\LocalizedException;

class Assign extends Action implements HttpPostActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::order_assign';

    /**
     * @param Context $context
     * @param OrderAssignmentInterface $orderAssignment
     */
    public function __construct(
        Context $context,
        private readonly OrderAssignmentInterface $orderAssignment
    ) {
        parent::__construct($context);
    }

    /**
     * @inheritDoc
     */
    public function execute()
    {
        $orderId = (int)$this->getRequest()->getParam('order_id');
        $%%{pkVar} = (int)$this->getRequest()->getParam('%%{pk}');
        try {
            if ($%%{pkVar}) {
                $this->orderAssignment->assign($orderId, $%%{pkVar});
            } else {
                $this->orderAssignment->remove($orderId);
            }
            $this->messageManager->addSuccessMessage(__('The order was updated.'));
        } catch (LocalizedException $e) {
            $this->messageManager->addErrorMessage($e->getMessage());
        }
        return $this->resultRedirectFactory->create()->setPath('sales/order/view', ['order_id' => $orderId]);
    }
}
