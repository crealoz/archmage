<?php
declare(strict_types=1);

namespace %%{ns}\Api\Data;

use Magento\Framework\Api\SearchResultsInterface;

/**
 * @api
 */
interface %%{Entity}SearchResultsInterface extends SearchResultsInterface
{
    /**
     * Get items
     *
     * @return \%%{ns}\Api\Data\%%{Entity}Interface[]
     */
    public function getItems();

    /**
     * Set items
     *
     * @param \%%{ns}\Api\Data\%%{Entity}Interface[] $items
     * @return $this
     */
    public function setItems(array $items);
}
