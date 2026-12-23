<?php
declare(strict_types=1);

namespace %%{ns}\ViewModel;

use Magento\Framework\App\RequestInterface;
use Magento\Framework\AuthorizationInterface;
use Magento\Framework\UrlInterface;
use Magento\Framework\View\Element\Block\ArgumentInterface;
use Magento\Sales\Api\OrderRepositoryInterface;
use %%{ns}\Model\Source\%%{Entity}Options;

class Order%%{Entity} implements ArgumentInterface
{
    /**
     * @param RequestInterface $request
     * @param OrderRepositoryInterface $orderRepository
     * @param %%{Entity}Options $options
     * @param AuthorizationInterface $authorization
     * @param UrlInterface $urlBuilder
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly OrderRepositoryInterface $orderRepository,
        private readonly %%{Entity}Options $options,
        private readonly AuthorizationInterface $authorization,
        private readonly UrlInterface $urlBuilder
    ) {
    }

    /**
     * May the user change the value
     *
     * @return bool
     */
    public function canAssign(): bool
    {
        return $this->authorization->isAllowed('%%{module}::order_assign');
    }

    /**
     * Id of the order on the page
     *
     * @return int
     */
    public function getOrderId(): int
    {
        return (int)$this->request->getParam('order_id');
    }

    /**
     * Current value
     *
     * @return int
     */
    public function getCurrentId(): int
    {
        return (int)$this->orderRepository->get($this->getOrderId())->getData('%%{pk}');
    }

    /**
     * Assignable values, plus the current one if it can no longer be assigned
     *
     * @return array
     */
    public function getOptions(): array
    {
        $current = $this->getCurrentId();
        $options = $this->options->getAssignable();
        if ($current && !in_array($current, array_map('intval', array_column($options, 'value')), true)) {
            foreach ($this->options->toOptionArray() as $option) {
                if ((int)$option['value'] === $current) {
                    $options[] = $option;
                }
            }
        }
        return $options;
    }

    /**
     * Where the form is sent
     *
     * @return string
     */
    public function getSaveUrl(): string
    {
        return $this->urlBuilder->getUrl('%%{route}/order/assign');
    }
}
