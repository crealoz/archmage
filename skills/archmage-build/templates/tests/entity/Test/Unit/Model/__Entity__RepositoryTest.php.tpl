<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Model;

use %%{ns}\Api\Data\%%{Entity}InterfaceFactory;
use %%{ns}\Api\Data\%%{Entity}SearchResultsInterface;
use %%{ns}\Api\Data\%%{Entity}SearchResultsInterfaceFactory;
use %%{ns}\Model\%%{Entity};
use %%{ns}\Model\%%{Entity}Repository;
use %%{ns}\Model\ResourceModel\%%{Entity} as %%{Entity}Resource;
use %%{ns}\Model\ResourceModel\%%{Entity}\Collection;
use %%{ns}\Model\ResourceModel\%%{Entity}\CollectionFactory;
use Magento\Framework\Api\Filter;
use Magento\Framework\Api\Search\FilterGroup;
use Magento\Framework\Api\SearchCriteria\CollectionProcessorInterface;
use Magento\Framework\Api\SearchCriteriaInterface;
use Magento\Framework\Exception\InputException;
use Magento\Framework\Exception\NoSuchEntityException;
use Magento\Framework\TestFramework\Unit\Helper\ObjectManager;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class %%{Entity}RepositoryTest extends TestCase
{
    private $resource;
    private $collectionFactory;
    private $searchResultsFactory;
    private $processor;
    private %%{Entity}Repository $repository;

    protected function setUp(): void
    {
        $this->resource = $this->createMock(%%{Entity}Resource::class);
        $factory = $this->createMock(%%{Entity}InterfaceFactory::class);
        $factory->method('create')->willReturnCallback(fn () => $this->entity([]));
        $this->collectionFactory = $this->createMock(CollectionFactory::class);
        $this->searchResultsFactory = $this->createMock(%%{Entity}SearchResultsInterfaceFactory::class);
        $this->processor = $this->createMock(CollectionProcessorInterface::class);
        $this->repository = (new ObjectManager($this))->getObject(%%{Entity}Repository::class, [
            'resource' => $this->resource,
            '%%{entityVar}Factory' => $factory,
            'collectionFactory' => $this->collectionFactory,
            'searchResultsFactory' => $this->searchResultsFactory,
            'collectionProcessor' => $this->processor,
        ]);
    }

    private function entity(array $data): %%{Entity}
    {
        $entity = (new ObjectManager($this))->getObject(%%{Entity}::class);
        $entity->setIdFieldName('%%{pk}');
        return $entity->addData($data);
    }

    #[DataProvider('validData')]
    public function testSavesValidData(array $data): void
    {
        $entity = $this->entity($data);
        $this->resource->expects($this->once())->method('save')->with($entity);
        $this->assertSame($entity, $this->repository->save($entity));
    }

    public static function validData(): array
    {
        return [
            'every field' => [%%{validData}],
            'only the required fields' => [%%{requiredData}],
        ];
    }

    #[DataProvider('invalidData')]
    public function testRefusesInvalidData(array $data): void
    {
        $this->resource->expects($this->never())->method('save');
        $this->expectException(InputException::class);
        $this->repository->save($this->entity($data));
    }

    public static function invalidData(): array
    {
        return [
%%{invalidCases}
        ];
    }

    public function testRefusesToUpdateAnUnknownOne(): void
    {
        $this->resource->expects($this->never())->method('save');
        $this->expectException(NoSuchEntityException::class);
        $this->repository->save($this->entity(['%%{pk}' => 99] + %%{validData}));
    }

    public function testReturnsAKnownOne(): void
    {
        $this->resource->method('load')->willReturnCallback(function ($model, $id) {
            $model->setData('%%{pk}', $id);
            return $this->resource;
        });
        $this->assertSame(7, $this->repository->getById(7)->get%%{Pk}());
    }

    public function testUnknownIdThrows(): void
    {
        $this->expectException(NoSuchEntityException::class);
        $this->repository->getById(99);
    }

    public function testDeletes(): void
    {
        $entity = $this->entity(['%%{pk}' => 7]);
        $this->resource->expects($this->once())->method('delete')->with($entity);
        $this->assertTrue($this->repository->delete($entity));
    }

    private function criteria(string $field, string $condition = 'eq'): SearchCriteriaInterface
    {
        $filter = new Filter(['field' => $field, 'value' => '1', 'condition_type' => $condition]);
        $criteria = $this->createMock(SearchCriteriaInterface::class);
        $criteria->method('getFilterGroups')->willReturn([new FilterGroup(['filters' => [$filter]])]);
        return $criteria;
    }

    public function testListAppliesTheCriteria(): void
    {
        $criteria = $this->criteria('%%{titleField}');
        $collection = $this->createMock(Collection::class);
        $collection->method('getItems')->willReturn([$this->entity(['%%{pk}' => 7])]);
        $collection->method('getSize')->willReturn(1);
        $this->collectionFactory->method('create')->willReturn($collection);
        $results = $this->createMock(%%{Entity}SearchResultsInterface::class);
        $results->expects($this->once())->method('setItems')->with($this->countOf(1));
        $results->expects($this->once())->method('setTotalCount')->with(1);
        $this->searchResultsFactory->method('create')->willReturn($results);
        $this->processor->expects($this->once())->method('process')->with($criteria, $collection);
        $this->assertSame($results, $this->repository->getList($criteria));
    }

    public function testListRefusesAnUnknownField(): void
    {
        $this->expectException(InputException::class);
        $this->repository->getList($this->criteria('not_a_field'));
    }

    public function testListRefusesAnUnknownCondition(): void
    {
        $this->expectException(InputException::class);
        $this->repository->getList($this->criteria('%%{titleField}', 'almost'));
    }
}
