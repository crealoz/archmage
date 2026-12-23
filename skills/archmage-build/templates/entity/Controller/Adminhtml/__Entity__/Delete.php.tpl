<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\%%{Entity};

use %%{ns}\Api\%%{Entity}RepositoryInterface;
use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\Exception\LocalizedException;

class Delete extends Action implements HttpPostActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::%%{entity}_delete';

    /**
     * @param Context $context
     * @param %%{Entity}RepositoryInterface $%%{entityVar}Repository
     */
    public function __construct(
        Context $context,
        private readonly %%{Entity}RepositoryInterface $%%{entityVar}Repository
    ) {
        parent::__construct($context);
    }

    /**
     * @inheritDoc
     */
    public function execute()
    {
        try {
            $this->%%{entityVar}Repository->deleteById((int)$this->getRequest()->getParam('%%{pk}'));
            $this->messageManager->addSuccessMessage(__('Deleted.'));
        } catch (LocalizedException $e) {
            $this->messageManager->addErrorMessage($e->getMessage());
        }
        return $this->resultRedirectFactory->create()->setPath('*/*/');
    }
}
