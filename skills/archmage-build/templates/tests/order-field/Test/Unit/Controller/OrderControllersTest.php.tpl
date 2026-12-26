<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Controller;

use %%{ns}\Api\OrderAssignmentInterface;
use %%{ns}\Controller\Adminhtml\Order\Assign;
use %%{ns}\Controller\Adminhtml\Order\MassAssign;
use Magento\Framework\Exception\LocalizedException;
use Magento\Sales\Model\ResourceModel\Order\Collection;
use Magento\Sales\Model\ResourceModel\Order\CollectionFactory;
use Magento\Ui\Component\MassAction\Filter;

class OrderControllersTest extends ControllerTestCase
{
    public function testAssign(): void
    {
        $service = $this->createMock(OrderAssignmentInterface::class);
        $service->expects($this->once())->method('assign')->with(3, 7)->willReturn(true);
        $this->controller(Assign::class, ['order_id' => '3', '%%{pk}' => '7'], ['orderAssignment' => $service])->execute();
        $this->assertCount(1, $this->success);
    }

    public function testAssignEmptyRemoves(): void
    {
        $service = $this->createMock(OrderAssignmentInterface::class);
        $service->expects($this->once())->method('remove')->with(3)->willReturn(true);
        $this->controller(Assign::class, ['order_id' => '3', '%%{pk}' => ''], ['orderAssignment' => $service])->execute();
        $this->assertSame([], $this->errors);
    }

    public function testMassAssign(): void
    {
        $service = $this->createMock(OrderAssignmentInterface::class);
        $service->expects($this->once())->method('assignMany')->with([1, 2], 7)->willReturn(2);
        $this->massAssign($service)->execute();
        $this->assertCount(1, $this->success);
    }

    public function testMassAssignReportsARefusal(): void
    {
        $service = $this->createMock(OrderAssignmentInterface::class);
        $service->method('assignMany')->willThrowException(new LocalizedException(__('Inactive')));
        $this->massAssign($service)->execute();
        $this->assertSame([], $this->success);
        $this->assertCount(1, $this->errors);
    }

    private function massAssign($service): object
    {
        $collection = $this->createMock(Collection::class);
        $collection->method('getAllIds')->willReturn([1, 2]);
        $factory = $this->createMock(CollectionFactory::class);
        $factory->method('create')->willReturn($collection);
        $filter = $this->createMock(Filter::class);
        $filter->method('getCollection')->willReturnArgument(0);
        return $this->controller(
            MassAssign::class,
            ['%%{pk}' => '7'],
            ['filter' => $filter, 'collectionFactory' => $factory, 'orderAssignment' => $service]
        );
    }
}
