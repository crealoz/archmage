<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Model;

use %%{ns}\Api\Data\%%{Entity}Interface;
use %%{ns}\Api\%%{Entity}RepositoryInterface;
use %%{ns}\Model\OrderAssignment;
use Magento\Framework\App\ResourceConnection;
use Magento\Framework\DB\Adapter\AdapterInterface;
use Magento\Framework\DB\Select;
use Magento\Framework\Exception\LocalizedException;
use Magento\Framework\Exception\NoSuchEntityException;
use Magento\Framework\TestFramework\Unit\Helper\ObjectManager;
use PHPUnit\Framework\TestCase;

class OrderAssignmentTest extends TestCase
{
    private $adapter;
    private $repository;
    private array $updates = [];
    private bool $otherOrders = true;
    private OrderAssignment $assignment;

    protected function setUp(): void
    {
        $select = $this->createMock(Select::class);
        foreach (['from', 'where', 'limit', 'columns'] as $method) {
            $select->method($method)->willReturnSelf();
        }
        $this->adapter = $this->createMock(AdapterInterface::class);
        $this->adapter->method('select')->willReturn($select);
        $this->adapter->method('fetchOne')->willReturnCallback(fn () => $this->otherOrders ? '1' : false);
        $this->adapter->method('fetchCol')->willReturn(['1', '2']);
        $this->adapter->method('update')->willReturnCallback(function ($table, $bind) {
            $this->updates[$table] = $bind['%%{pk}'];
            return 1;
        });
        $connection = $this->createMock(ResourceConnection::class);
        $connection->method('getConnection')->willReturn($this->adapter);
        $connection->method('getTableName')->willReturnArgument(0);
        $this->repository = $this->createMock(%%{Entity}RepositoryInterface::class);
        $this->assignment = (new ObjectManager($this))->getObject(OrderAssignment::class, [
            'resourceConnection' => $connection,
            '%%{entityVar}Repository' => $this->repository,
        ]);
    }

    private function givenEntity(bool $active): void
    {
        $entity = $this->createMock(%%{Entity}Interface::class);
        $entity->method('get%%{Pk}')->willReturn(7);
%%[active
        $entity->method('getIsActive')->willReturn($active);
%%]active
        $this->repository->method('getById')->willReturn($entity);
    }

    public function testAssignUpdatesTheOrderAndItsGridRow(): void
    {
        $this->givenEntity(true);
        $this->adapter->expects($this->once())->method('beginTransaction');
        $this->adapter->expects($this->once())->method('commit');
        $this->assertTrue($this->assignment->assign(1, 7));
        $this->assertEquals(['sales_order' => 7, 'sales_order_grid' => 7], $this->updates);
    }

    public function testRemove(): void
    {
        $this->repository->expects($this->never())->method('getById');
        $this->assignment->remove(1);
        $this->assertSame(['sales_order' => null, 'sales_order_grid' => null], $this->updates);
    }

    public function testAssignManyReturnsTheCount(): void
    {
        $this->givenEntity(true);
        $this->assertSame(2, $this->assignment->assignMany([1, 2], 7));
        $this->assertCount(2, $this->updates);
    }

    public function testAnEmptySelectionTouchesNothing(): void
    {
        $this->givenEntity(true);
        $this->assertSame(0, $this->assignment->assignMany([], 7));
        $this->assertSame([], $this->updates);
    }

%%[active
    public function testRefusesAnInactiveOne(): void
    {
        $this->givenEntity(false);
        $this->adapter->expects($this->never())->method('update');
        $this->expectException(LocalizedException::class);
        $this->assignment->assign(1, 7);
    }

    public function testKeepsOneThatBecameInactive(): void
    {
        // No order would get a new value: the query finds none.
        $this->otherOrders = false;
        $this->givenEntity(false);
        $this->assertSame(1, $this->assignment->assignMany([1], 7));
        $this->assertCount(2, $this->updates);
    }

%%]active
    public function testRefusesAnUnknownOne(): void
    {
        $this->repository->method('getById')->willThrowException(new NoSuchEntityException());
        $this->adapter->expects($this->never())->method('update');
        $this->expectException(NoSuchEntityException::class);
        $this->assignment->assignMany([1], 99);
    }

    public function testRefusesAnUnknownOrder(): void
    {
        $this->otherOrders = false;
        $this->givenEntity(true);
        $this->adapter->expects($this->never())->method('update');
        $this->expectException(NoSuchEntityException::class);
        $this->assignment->assign(99, 7);
    }
}
