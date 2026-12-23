<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\%%{Entity};

use Magento\Backend\App\Action;
use Magento\Framework\App\Action\HttpGetActionInterface;
use Magento\Framework\Controller\ResultFactory;

class Index extends Action implements HttpGetActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::%%{entity}';

    /**
     * @inheritDoc
     */
    public function execute()
    {
        $page = $this->resultFactory->create(ResultFactory::TYPE_PAGE);
        $page->setActiveMenu('%%{module}::%%{entity}');
        $page->getConfig()->getTitle()->prepend(__('%%{labelsPhp}'));
        return $page;
    }
}
