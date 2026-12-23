<?php
declare(strict_types=1);

namespace %%{ns}\Model\ResourceModel\%%{Entity};

use Magento\Framework\Model\ResourceModel\Db\Collection\AbstractCollection;
use %%{ns}\Model\%%{Entity};
use %%{ns}\Model\ResourceModel\%%{Entity} as %%{Entity}Resource;

class Collection extends AbstractCollection
{
    /**
     * @var string
     */
    protected $_idFieldName = '%%{pk}';

    /**
     * @inheritDoc
     */
    protected function _construct()
    {
        $this->_init(%%{Entity}::class, %%{Entity}Resource::class);
    }
}
