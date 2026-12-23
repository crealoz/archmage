<?php
declare(strict_types=1);

namespace %%{ns}\Block\Adminhtml\%%{Entity}\Edit;

use Magento\Framework\App\RequestInterface;
use Magento\Framework\Escaper;
use Magento\Framework\UrlInterface;
use Magento\Framework\View\Element\UiComponent\Control\ButtonProviderInterface;

class DeleteButton implements ButtonProviderInterface
{
    /**
     * @param RequestInterface $request
     * @param UrlInterface $urlBuilder
     * @param Escaper $escaper
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly UrlInterface $urlBuilder,
        private readonly Escaper $escaper
    ) {
    }

    /**
     * @inheritDoc
     */
    public function getButtonData()
    {
        $id = (int)$this->request->getParam('%%{pk}');
        if (!$id) {
            return [];
        }
        // deleteConfirm() sends a POST with the form key when it gets a third argument.
        return [
            'label' => __('Delete'),
            'class' => 'delete',
            'aclResource' => '%%{module}::%%{entity}_delete',
            'on_click' => sprintf(
                "deleteConfirm('%s', '%s', {\"data\": {}})",
                $this->escaper->escapeJs($this->escaper->escapeHtml(__('Are you sure you want to delete this?'))),
                $this->urlBuilder->getUrl('%%{route}/%%{entityUrl}/delete', ['%%{pk}' => $id])
            ),
            'sort_order' => 20,
        ];
    }
}
