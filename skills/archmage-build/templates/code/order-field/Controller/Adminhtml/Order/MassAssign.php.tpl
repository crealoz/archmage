<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\Order;

use %%{ns}\Api\OrderAssignmentInterface;
use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\Exception\LocalizedException;
use Magento\Sales\Model\ResourceModel\Order\CollectionFactory;
use Magento\Ui\Component\MassAction\Filter;

class MassAssign extends Action implements HttpPostActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::order_assign';

    /**
     * @param Context $context
     * @param Filter $filter
     * @param CollectionFactory $collectionFactory
     * @param OrderAssignmentInterface $orderAssignment
     */
    public function __construct(
        Context $context,
        private readonly Filter $filter,
        private readonly CollectionFactory $collectionFactory,
        private readonly OrderAssignmentInterface $orderAssignment
    ) {
        parent::__construct($context);
    }

    /**
     * @inheritDoc
     */
    public function execute()
    {
        $redirect = $this->resultRedirectFactory->create()->setPath('sales/order/index');
        $%%{pkVar} = (int)$this->getRequest()->getParam('%%{pk}');
        if (!$%%{pkVar}) {
            $this->messageManager->addErrorMessage(__('Choose a value to assign.'));
            return $redirect;
        }
        try {
            $orderIds = $this->filter->getCollection($this->collectionFactory->create())->getAllIds();
            $count = $this->orderAssignment->assignMany(array_map('intval', $orderIds), $%%{pkVar});
            $this->messageManager->addSuccessMessage(__('%1 order(s) updated.', $count));
        } catch (LocalizedException $e) {
            $this->messageManager->addErrorMessage($e->getMessage());
        }
        return $redirect;
    }
}
