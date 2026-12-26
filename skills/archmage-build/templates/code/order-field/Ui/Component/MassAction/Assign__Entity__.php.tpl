<?php
declare(strict_types=1);

namespace %%{ns}\Ui\Component\MassAction;

use Magento\Framework\AuthorizationInterface;
use Magento\Framework\UrlInterface;
use Magento\Framework\View\Element\UiComponent\ContextInterface;
use Magento\Ui\Component\Action;
use %%{ns}\Model\Source\%%{Entity}Options;

class Assign%%{Entity} extends Action
{
    /**
     * @param ContextInterface $context
     * @param %%{Entity}Options $options
     * @param UrlInterface $urlBuilder
     * @param AuthorizationInterface $authorization
     * @param array $components
     * @param array $data
     */
    public function __construct(
        ContextInterface $context,
        private readonly %%{Entity}Options $options,
        private readonly UrlInterface $urlBuilder,
        private readonly AuthorizationInterface $authorization,
        array $components = [],
        array $data = []
    ) {
        parent::__construct($context, $components, $data);
    }

    /**
     * One sub-action per assignable value; hidden when there is none or when the user may not assign
     *
     * @return void
     */
    public function prepare()
    {
        $actions = $this->authorization->isAllowed('%%{module}::order_assign') ? $this->getSubActions() : [];
        $this->setData('config', ['actions' => $actions, 'actionDisable' => !$actions] + $this->getConfiguration());
        parent::prepare();
    }

    /**
     * Build the sub-actions
     *
     * @return array
     */
    private function getSubActions(): array
    {
        $actions = [];
        foreach ($this->options->getAssignable() as $option) {
            $actions[] = [
                'type' => '%%{entity}_' . $option['value'],
                'label' => $option['label'],
                'url' => $this->urlBuilder->getUrl('%%{route}/order/massAssign', ['%%{pk}' => $option['value']]),
                '__disableTmpl' => true,
            ];
        }
        return $actions;
    }
}
