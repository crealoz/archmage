<?php
declare(strict_types=1);

namespace %%{ns}\Controller\Adminhtml\%%{Entity};

use %%{ns}\Api\%%{Entity}RepositoryInterface;
use %%{ns}\Api\Data\%%{Entity}InterfaceFactory;
use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\App\Request\DataPersistorInterface;
use Magento\Framework\Exception\LocalizedException;

class Save extends Action implements HttpPostActionInterface
{
    /**
     * @inheritDoc
     */
    public const ADMIN_RESOURCE = '%%{module}::%%{entity}_save';

    /**
     * @param Context $context
     * @param %%{Entity}RepositoryInterface $%%{entityVar}Repository
     * @param %%{Entity}InterfaceFactory $%%{entityVar}Factory
     * @param DataPersistorInterface $dataPersistor
     */
    public function __construct(
        Context $context,
        private readonly %%{Entity}RepositoryInterface $%%{entityVar}Repository,
        private readonly %%{Entity}InterfaceFactory $%%{entityVar}Factory,
        private readonly DataPersistorInterface $dataPersistor
    ) {
        parent::__construct($context);
    }

    /**
     * @inheritDoc
     */
    public function execute()
    {
        $redirect = $this->resultRedirectFactory->create();
        $data = (array)$this->getRequest()->getPostValue();
        $id = (int)($data['%%{pk}'] ?? 0);
        try {
            $%%{entityVar} = $id ? $this->%%{entityVar}Repository->getById($id) : $this->%%{entityVar}Factory->create();
%%{formSetters}
            $this->%%{entityVar}Repository->save($%%{entityVar});
            $this->dataPersistor->clear('%%{table}');
            $this->messageManager->addSuccessMessage(__('Saved.'));
            return $redirect->setPath('*/*/');
        } catch (LocalizedException $e) {
            $this->messageManager->addErrorMessage($e->getMessage());
        }
        $this->dataPersistor->set('%%{table}', $data);
        return $id ? $redirect->setPath('*/*/edit', ['%%{pk}' => $id]) : $redirect->setPath('*/*/new');
    }
}
