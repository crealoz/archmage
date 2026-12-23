<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Controller;

use %%{ns}\Api\Data\%%{Entity}InterfaceFactory;
use %%{ns}\Api\%%{Entity}RepositoryInterface;
use %%{ns}\Controller\Adminhtml\%%{Entity}\Delete;
use %%{ns}\Controller\Adminhtml\%%{Entity}\Save;
use %%{ns}\Model\%%{Entity};
use Magento\Framework\Exception\LocalizedException;
use Magento\Framework\TestFramework\Unit\Helper\ObjectManager;

class %%{Entity}ControllersTest extends ControllerTestCase
{
    private const POST = %%{formPost};

    private function entity(array $data = []): %%{Entity}
    {
        $entity = (new ObjectManager($this))->getObject(%%{Entity}::class);
        $entity->setIdFieldName('%%{pk}');
        return $entity->addData($data);
    }

    private function save(array $params, $repository): void
    {
        $factory = $this->createMock(%%{Entity}InterfaceFactory::class);
        $factory->method('create')->willReturnCallback(fn () => $this->entity());
        $this->controller(Save::class, $params, [
            '%%{entityVar}Repository' => $repository,
            '%%{entityVar}Factory' => $factory,
        ])->execute();
    }

    public function testSaveCreatesWithEveryField(): void
    {
        $repository = $this->createMock(%%{Entity}RepositoryInterface::class);
        $repository->expects($this->once())->method('save')->with($this->callback(function ($entity) {
            $this->assertEmpty($entity->get%%{Pk}());
            foreach (%%{validData} as $field => $value) {
                $this->assertSame($value, $entity->getData($field), $field);
            }
            return true;
        }))->willReturnArgument(0);
        $this->save(['%%{pk}' => ''] + self::POST, $repository);
        $this->assertCount(1, $this->success);
        $this->assertSame([], $this->errors);
    }

    public function testSaveUpdatesTheExistingOne(): void
    {
        $repository = $this->createMock(%%{Entity}RepositoryInterface::class);
        $repository->expects($this->once())->method('getById')->with(7)
            ->willReturn($this->entity(['%%{pk}' => 7, '%%{titleField}' => 'Old']));
        $repository->expects($this->once())->method('save')->with($this->callback(
            fn ($entity) => $entity->get%%{TitleField}() === '%%{titleSample}' && $entity->get%%{Pk}() === 7
        ))->willReturnArgument(0);
        $this->save(['%%{pk}' => '7'] + self::POST, $repository);
        $this->assertCount(1, $this->success);
    }

    public function testSaveReportsARefusal(): void
    {
        $repository = $this->createMock(%%{Entity}RepositoryInterface::class);
        $repository->method('save')->willThrowException(new LocalizedException(__('Refused')));
        $this->save(self::POST, $repository);
        $this->assertSame([], $this->success);
        $this->assertCount(1, $this->errors);
    }

    public function testDelete(): void
    {
        $repository = $this->createMock(%%{Entity}RepositoryInterface::class);
        $repository->expects($this->once())->method('deleteById')->with(7)->willReturn(true);
        $this->controller(Delete::class, ['%%{pk}' => '7'], ['%%{entityVar}Repository' => $repository])->execute();
        $this->assertCount(1, $this->success);
    }
}
