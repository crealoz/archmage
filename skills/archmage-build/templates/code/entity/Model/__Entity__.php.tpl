<?php
declare(strict_types=1);

namespace %%{ns}\Model;

use Magento\Framework\Model\AbstractModel;
use %%{ns}\Api\Data\%%{Entity}Interface;
use %%{ns}\Model\ResourceModel\%%{Entity} as %%{Entity}Resource;

class %%{Entity} extends AbstractModel implements %%{Entity}Interface
{
    /**
     * @var string
     */
    protected $_eventPrefix = '%%{table}';

    /**
     * @inheritDoc
     */
    protected function _construct()
    {
        $this->_init(%%{Entity}Resource::class);
    }

    /**
     * @inheritDoc
     */
    public function get%%{Pk}(): ?int
    {
        $value = $this->getData(self::%%{PK});
        return $value === null ? null : (int)$value;
    }

    /**
     * @inheritDoc
     */
    public function set%%{Pk}(?int $%%{pkVar}): self
    {
        return $this->setData(self::%%{PK}, $%%{pkVar});
    }

%%{modelAccessors}

    /**
     * @inheritDoc
     */
    public function getCreatedAt(): ?string
    {
        return $this->getData(self::CREATED_AT);
    }

    /**
     * @inheritDoc
     */
    public function getUpdatedAt(): ?string
    {
        return $this->getData(self::UPDATED_AT);
    }
}
