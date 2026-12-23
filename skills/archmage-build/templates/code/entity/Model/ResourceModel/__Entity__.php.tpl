<?php
declare(strict_types=1);

namespace %%{ns}\Model\ResourceModel;

%%[unique
use Magento\Framework\Model\AbstractModel;
%%]unique
use Magento\Framework\Model\ResourceModel\Db\AbstractDb;

class %%{Entity} extends AbstractDb
{
    /**
     * @inheritDoc
     */
    protected function _construct()
    {
        $this->_init('%%{table}', '%%{pk}');
    }
%%[unique

    /**
     * Name the field in the error when a value is already taken. An empty value is no value: several may have none
     *
     * @param AbstractModel $object
     * @return $this
     */
    protected function _beforeSave(AbstractModel $object)
    {
        $this->_uniqueFields = [];
        foreach ([
%%{uniqueChecks}
        ] as $field => $title) {
            if (trim((string)$object->getData($field)) === '') {
                $object->setData($field, null);
                continue;
            }
            $this->_uniqueFields[] = ['field' => $field, 'title' => $title];
        }
        return parent::_beforeSave($object);
    }
%%]unique
}
