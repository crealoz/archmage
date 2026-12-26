<?php
declare(strict_types=1);

namespace %%{ns}Preview\Controller\Index;

use Magento\Framework\App\Action\HttpGetActionInterface;
use Magento\Framework\App\RequestInterface;
use Magento\Framework\Controller\ResultInterface;
use Magento\Framework\Exception\NotFoundException;
use Magento\Framework\ObjectManagerInterface;
use Magento\Framework\View\Element\Template;
use Magento\Framework\View\Result\PageFactory;

/**
 * ?view=...&example=... shows an example. &template=hyva/name picks another template than <view>.phtml.
 * &error=... makes the actions fail with that error, &then=... names the example they answer with.
 */
class Index implements HttpGetActionInterface
{
    private const VIEWS = %%{views};

    /**
     * @param RequestInterface $request
     * @param PageFactory $pageFactory
     * @param ObjectManagerInterface $objectManager
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly PageFactory $pageFactory,
        private readonly ObjectManagerInterface $objectManager
    ) {
    }

    /**
     * @inheritdoc
     */
    public function execute(): ResultInterface
    {
        $view = (string)$this->request->getParam('view');
        $template = (string)$this->request->getParam('template', $view);
        if (!isset(self::VIEWS[$view]) || !preg_match('#^[a-z0-9_-]+(/[a-z0-9_-]+)*$#', $template)) {
            throw new NotFoundException(__('Views: %1', implode(', ', array_keys(self::VIEWS))));
        }
        $viewModel = $this->objectManager->get(self::VIEWS[$view]);
        $viewModel->getState();
        $page = $this->pageFactory->create();
        $page->getConfig()->getTitle()->set($view);
        /** @var Template $block */
        $block = $page->getLayout()->getBlock('archmage.preview');
        $block->setData('view_model', $viewModel);
        $block->setTemplate('%%{module}::' . $template . '.phtml');
        return $page;
    }
}
