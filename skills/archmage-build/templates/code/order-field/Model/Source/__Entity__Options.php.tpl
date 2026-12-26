<?php
declare(strict_types=1);

namespace %%{ns}\Model\Source;

use Magento\Framework\Data\OptionSourceInterface;
use %%{ns}\Model\ResourceModel\%%{Entity}\CollectionFactory;

class %%{Entity}Options implements OptionSourceInterface
{
    /**
     * Filter value for the orders that have none. See Plugin\Order%%{Entity}Filter.
     */
    public const NONE = 'none';

    /**
     * @param CollectionFactory $collectionFactory
     */
    public function __construct(
        private readonly CollectionFactory $collectionFactory
    ) {
    }

    /**
     * For the order grid: all of them, it must be able to name each one, plus "None" for the filter
     *
     * @return array
     */
    public function toOptionArray()
    {
        return array_merge([['value' => self::NONE, 'label' => __('None')]], $this->load(false));
    }

    /**
     * Those that can be assigned
     *
     * @return array
     */
    public function getAssignable(): array
    {
        return $this->load(true);
    }

    /**
     * Read the options
     *
     * @param bool $assignableOnly
     * @return array
     */
    private function load(bool $assignableOnly): array
    {
        $collection = $this->collectionFactory->create();
%%[active
        if ($assignableOnly) {
            $collection->addFieldToFilter('is_active', 1);
        }
%%]active
        $collection->setOrder('%%{titleField}', 'ASC');
        $options = [];
        foreach ($collection->getItems() as $item) {
            $options[] = ['value' => $item->getId(), 'label' => $item->get%%{TitleField}()];
        }
        return $options;
    }
}
