<?php
declare(strict_types=1);

namespace %%{ns}\Ui\Component\Listing\Column;

use Magento\Framework\AuthorizationInterface;
use Magento\Framework\UrlInterface;
use Magento\Framework\View\Element\UiComponent\ContextInterface;
use Magento\Framework\View\Element\UiComponentFactory;
use Magento\Ui\Component\Listing\Columns\Column;

class %%{Entity}Actions extends Column
{
    /**
     * @param ContextInterface $context
     * @param UiComponentFactory $uiComponentFactory
     * @param UrlInterface $urlBuilder
     * @param AuthorizationInterface $authorization
     * @param array $components
     * @param array $data
     */
    public function __construct(
        ContextInterface $context,
        UiComponentFactory $uiComponentFactory,
        private readonly UrlInterface $urlBuilder,
        private readonly AuthorizationInterface $authorization,
        array $components = [],
        array $data = []
    ) {
        parent::__construct($context, $uiComponentFactory, $components, $data);
    }

    /**
     * @inheritDoc
     */
    public function prepareDataSource(array $dataSource)
    {
        $canSave = $this->authorization->isAllowed('%%{module}::%%{entity}_save');
        $canDelete = $this->authorization->isAllowed('%%{module}::%%{entity}_delete');
        foreach ($dataSource['data']['items'] ?? [] as $key => $item) {
            $id = ['%%{pk}' => $item['%%{pk}']];
            $actions = [];
            if ($canSave) {
                $actions['edit'] = [
                    'href' => $this->urlBuilder->getUrl('%%{route}/%%{entityUrl}/edit', $id),
                    'label' => __('Edit'),
                ];
            }
            if ($canDelete) {
                $actions['delete'] = [
                    'href' => $this->urlBuilder->getUrl('%%{route}/%%{entityUrl}/delete', $id),
                    'label' => __('Delete'),
                    'confirm' => [
                        'title' => __('Delete'),
                        'message' => __('Are you sure you want to delete this?'),
                    ],
                    'post' => true,
                ];
            }
            $dataSource['data']['items'][$key][$this->getData('name')] = $actions;
        }
        return $dataSource;
    }
}
