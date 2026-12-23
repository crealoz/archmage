<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\%%{Entity};

use %%{ns}\Api\%%{Entity}RepositoryInterface;
use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpGetActionInterface;
use Magento\Framework\Controller\ResultFactory;
use Magento\Framework\Exception\NoSuchEntityException;

class Edit extends Action implements HttpGetActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::%%{entity}_save';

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
        $id = (int)$this->getRequest()->getParam('%%{pk}');
        $title = __('New: %1', __('%%{labelPhp}'));
        if ($id) {
            try {
                $title = $this->%%{entityVar}Repository->getById($id)->get%%{TitleField}();
            } catch (NoSuchEntityException $e) {
                $this->messageManager->addErrorMessage($e->getMessage());
                return $this->resultRedirectFactory->create()->setPath('*/*/');
            }
        }
        $page = $this->resultFactory->create(ResultFactory::TYPE_PAGE);
        $page->setActiveMenu('%%{module}::%%{entity}');
        $page->getConfig()->getTitle()->prepend(__('%%{labelsPhp}'));
        $page->getConfig()->getTitle()->prepend($title);
        return $page;
    }
}
