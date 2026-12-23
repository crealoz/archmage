<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Plugin;

use %%{ns}\Api\OrderAssignmentInterface;
use %%{ns}\Model\Source\%%{Entity}Options;
use %%{ns}\Plugin\Keep%%{Entity}OnOrderEdit;
use %%{ns}\Plugin\Order%%{Entity}Filter;
use Magento\Backend\Model\Session\Quote;
use Magento\Framework\Exception\LocalizedException;
use Magento\Framework\Message\ManagerInterface;
use Magento\Sales\Model\AdminOrder\Create;
use Magento\Sales\Model\Order;
use Magento\Sales\Model\ResourceModel\Order\Grid\Collection;
use PHPUnit\Framework\TestCase;

class OrderPluginsTest extends TestCase
{
    /** @param int|null $value value of the edited order, null when there is none */
    private function create(?int $value, $assignment, $messages): void
    {
        $edited = $this->createMock(Order::class);
        $edited->method('getData')->with('%%{pk}')->willReturn($value);
        $session = $this->createMock(Quote::class);
        $session->method('getOrder')->willReturn($edited);
        $create = $this->createMock(Create::class);
        $create->method('getSession')->willReturn($session);
        $order = $this->createMock(Order::class);
        $order->method('getId')->willReturn('12');
        $this->assertSame($order, (new Keep%%{Entity}OnOrderEdit($assignment, $messages))->afterCreateOrder($create, $order));
    }

    public function testAnEditedOrderKeepsItsValue(): void
    {
        $assignment = $this->createMock(OrderAssignmentInterface::class);
        $assignment->expects($this->once())->method('assign')->with(12, 7)->willReturn(true);
        $this->create(7, $assignment, $this->createMock(ManagerInterface::class));
    }

    public function testANewOrderHasNone(): void
    {
        $assignment = $this->createMock(OrderAssignmentInterface::class);
        $assignment->expects($this->never())->method('assign');
        $this->create(null, $assignment, $this->createMock(ManagerInterface::class));
    }

    public function testARefusalDoesNotLoseTheNewOrder(): void
    {
        $assignment = $this->createMock(OrderAssignmentInterface::class);
        $assignment->method('assign')->willThrowException(new LocalizedException(__('Refused')));
        $messages = $this->createMock(ManagerInterface::class);
        $messages->expects($this->once())->method('addWarningMessage');
        $this->create(7, $assignment, $messages);
    }

    public function testTheGridFindsTheOrdersWithoutValue(): void
    {
        $plugin = new Order%%{Entity}Filter();
        $grid = $this->createMock(Collection::class);
        $none = ['eq' => %%{Entity}Options::NONE];
        $this->assertSame(['%%{pk}', ['null' => true]], $plugin->beforeAddFieldToFilter($grid, '%%{pk}', $none));
        $this->assertSame(['%%{pk}', ['eq' => '7']], $plugin->beforeAddFieldToFilter($grid, '%%{pk}', ['eq' => '7']));
        $this->assertSame(['status', $none], $plugin->beforeAddFieldToFilter($grid, 'status', $none));
    }
}
