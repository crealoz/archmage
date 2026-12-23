<?php
declare(strict_types=1);

namespace %%{ns}\Model\%%{Entity};

use Magento\Framework\App\Request\DataPersistorInterface;
use Magento\Ui\DataProvider\AbstractDataProvider;
use %%{ns}\Model\ResourceModel\%%{Entity}\CollectionFactory;

class DataProvider extends AbstractDataProvider
{
    /**
     * @var array|null
     */
    private ?array $loadedData = null;

    /**
     * @param string $name
     * @param string $primaryFieldName
     * @param string $requestFieldName
     * @param CollectionFactory $collectionFactory
     * @param DataPersistorInterface $dataPersistor
     * @param array $meta
     * @param array $data
     */
    public function __construct(
        $name,
        $primaryFieldName,
        $requestFieldName,
        CollectionFactory $collectionFactory,
        private readonly DataPersistorInterface $dataPersistor,
        array $meta = [],
        array $data = []
    ) {
        parent::__construct($name, $primaryFieldName, $requestFieldName, $meta, $data);
        $this->collection = $collectionFactory->create();
    }

    /**
     * @inheritDoc
     */
    public function getData()
    {
        if ($this->loadedData === null) {
            $this->loadedData = [];
            foreach ($this->collection->getItems() as $item) {
                $this->loadedData[$item->getId()] = $item->getData();
            }
            // Input of a refused save. The key is empty for a new one, as in the form provider.
            $refused = $this->dataPersistor->get('%%{table}');
            if ($refused) {
                $this->loadedData[$refused['%%{pk}'] ?? ''] = $refused;
                $this->dataPersistor->clear('%%{table}');
            }
        }
        return $this->loadedData;
    }
}
