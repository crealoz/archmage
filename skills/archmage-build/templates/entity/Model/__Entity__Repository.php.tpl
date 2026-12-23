<?php
declare(strict_types=1);

namespace %%{ns}\Model;

use Magento\Framework\Api\SearchCriteria\CollectionProcessorInterface;
use Magento\Framework\Api\SearchCriteriaInterface;
use Magento\Framework\Exception\CouldNotDeleteException;
use Magento\Framework\Exception\CouldNotSaveException;
use Magento\Framework\Exception\InputException;
use Magento\Framework\Exception\LocalizedException;
use Magento\Framework\Exception\NoSuchEntityException;
use %%{ns}\Api\Data\%%{Entity}Interface;
use %%{ns}\Api\Data\%%{Entity}InterfaceFactory;
use %%{ns}\Api\Data\%%{Entity}SearchResultsInterface;
use %%{ns}\Api\Data\%%{Entity}SearchResultsInterfaceFactory;
use %%{ns}\Api\%%{Entity}RepositoryInterface;
use %%{ns}\Model\ResourceModel\%%{Entity} as %%{Entity}Resource;
use %%{ns}\Model\ResourceModel\%%{Entity}\CollectionFactory;

class %%{Entity}Repository implements %%{Entity}RepositoryInterface
{
    private const COLUMNS = [%%{columns}];
    private const OPERATORS = [
        'eq', 'neq', 'like', 'nlike', 'in', 'nin', 'null', 'notnull', 'gt', 'lt', 'gteq', 'lteq', 'moreq',
        'finset', 'nfinset', 'from', 'to',
    ];

    /**
     * @param %%{Entity}Resource $resource
     * @param %%{Entity}InterfaceFactory $%%{entityVar}Factory
     * @param CollectionFactory $collectionFactory
     * @param %%{Entity}SearchResultsInterfaceFactory $searchResultsFactory
     * @param CollectionProcessorInterface $collectionProcessor
     */
    public function __construct(
        private readonly %%{Entity}Resource $resource,
        private readonly %%{Entity}InterfaceFactory $%%{entityVar}Factory,
        private readonly CollectionFactory $collectionFactory,
        private readonly %%{Entity}SearchResultsInterfaceFactory $searchResultsFactory,
        private readonly CollectionProcessorInterface $collectionProcessor
    ) {
    }

    /**
     * @inheritDoc
     */
    public function save(%%{Entity}Interface $%%{entityVar}): %%{Entity}Interface
    {
        $this->validate($%%{entityVar});
        if ($%%{entityVar}->get%%{Pk}()) {
            $this->getById($%%{entityVar}->get%%{Pk}());
        }
        try {
            $this->resource->save($%%{entityVar});
            // The database fills in defaults and dates: return what is stored.
            $this->resource->load($%%{entityVar}, $%%{entityVar}->get%%{Pk}());
        } catch (LocalizedException $e) {
            throw $e;
        } catch (\Exception $e) {
            throw new CouldNotSaveException(__('Could not save "%1".', __('%%{labelPhp}')), $e);
        }
        return $%%{entityVar};
    }

    /**
     * @inheritDoc
     */
    public function getById(int $%%{pkVar}): %%{Entity}Interface
    {
        $%%{entityVar} = $this->%%{entityVar}Factory->create();
        $this->resource->load($%%{entityVar}, $%%{pkVar});
        if (!$%%{entityVar}->get%%{Pk}()) {
            throw NoSuchEntityException::singleField('%%{pk}', $%%{pkVar});
        }
        return $%%{entityVar};
    }

    /**
     * @inheritDoc
     */
    public function getList(SearchCriteriaInterface $searchCriteria): %%{Entity}SearchResultsInterface
    {
        $this->validateCriteria($searchCriteria);
        $collection = $this->collectionFactory->create();
        $this->collectionProcessor->process($searchCriteria, $collection);
        $results = $this->searchResultsFactory->create();
        $results->setSearchCriteria($searchCriteria);
        $results->setItems($collection->getItems());
        $results->setTotalCount($collection->getSize());
        return $results;
    }

    /**
     * @inheritDoc
     */
    public function delete(%%{Entity}Interface $%%{entityVar}): bool
    {
        try {
            $this->resource->delete($%%{entityVar});
        } catch (\Exception $e) {
            throw new CouldNotDeleteException(__('Could not delete "%1".', __('%%{labelPhp}')), $e);
        }
        return true;
    }

    /**
     * @inheritDoc
     */
    public function deleteById(int $%%{pkVar}): bool
    {
        return $this->delete($this->getById($%%{pkVar}));
    }

    /**
     * An unknown column or operator would end as an SQL error
     *
     * @param SearchCriteriaInterface $searchCriteria
     * @return void
     * @throws InputException
     */
    private function validateCriteria(SearchCriteriaInterface $searchCriteria): void
    {
        $fields = [];
        foreach ($searchCriteria->getFilterGroups() ?: [] as $group) {
            foreach ($group->getFilters() ?: [] as $filter) {
                $fields[] = $filter->getField();
                if (!in_array($filter->getConditionType() ?: 'eq', self::OPERATORS, true)) {
                    throw new InputException(__('"%1" is not a condition type.', $filter->getConditionType()));
                }
            }
        }
        foreach ($searchCriteria->getSortOrders() ?: [] as $sortOrder) {
            $fields[] = $sortOrder->getField();
        }
        foreach ($fields as $field) {
            if (!in_array($field, self::COLUMNS, true)) {
                throw new InputException(__('"%1" is not a field to search or sort on.', $field));
            }
        }
    }

    /**
     * Shared by the admin form and the API
     *
     * @param %%{Entity}Interface $%%{entityVar}
     * @return void
     * @throws InputException
     */
    private function validate(%%{Entity}Interface $%%{entityVar}): void
    {
%%{validation}
    }
}
