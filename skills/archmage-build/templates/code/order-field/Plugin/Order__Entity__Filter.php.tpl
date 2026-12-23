<?php
declare(strict_types=1);

namespace %%{ns}\Plugin;

use Magento\Sales\Model\ResourceModel\Order\Grid\Collection;
use %%{ns}\Model\Source\%%{Entity}Options;

class Order%%{Entity}Filter
{
    /**
     * Turn the "None" option of the order grid filter into IS NULL
     *
     * @param Collection $subject
     * @param string|array $field
     * @param string|int|array|null $condition
     * @return array
     * @SuppressWarnings(PHPMD.UnusedFormalParameter)
     */
    public function beforeAddFieldToFilter(Collection $subject, $field, $condition = null): array
    {
        if ($field === '%%{pk}' && ($condition['eq'] ?? null) === %%{Entity}Options::NONE) {
            $condition = ['null' => true];
        }
        return [$field, $condition];
    }
}
