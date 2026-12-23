<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Plugin;

%%[order
use %%{ns}\Api\OrderAssignmentInterface;
%%]order
use %%{ns}\Api\%%{Entity}RepositoryInterface;
use %%{ns}\Plugin\CheckApiRequest;
use Magento\Framework\Exception\InputException;
use Magento\Framework\Reflection\MethodsMap;
use Magento\Framework\Webapi\Rest\Request;
use Magento\Webapi\Controller\Rest\InputParamsResolver;
use Magento\Webapi\Controller\Rest\Router\Route;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/** A request outside the service contract must be refused, not half understood. */
class CheckApiRequestTest extends TestCase
{
    private const VALID = %%{validData};
    private const REPOSITORY = %%{Entity}RepositoryInterface::class;

    private function check(string $http, string $path, array $url, string $service, string $method, array $body, array $query): void
    {
        $request = $this->createMock(Request::class);
        $request->method('getHttpMethod')->willReturn($http);
        $request->method('getParam')->willReturnCallback(fn ($name) => $url[$name] ?? null);
        $request->method('getQueryValue')->willReturn($query);
        $request->method('getBodyParams')->willReturn($body);
        $request->method('getContent')->willReturn($body ? json_encode($body) : '');
        $route = (new Route($path))->setServiceClass($service)->setServiceMethod($method);
        $resolver = $this->createMock(InputParamsResolver::class);
        $resolver->method('getRoute')->willReturn($route);
        $map = $this->createMock(MethodsMap::class);
        $map->method('getMethodParams')->willReturnCallback(fn ($class, $name) => array_map(
            fn ($param) => ['name' => $param->getName(), 'type' => ltrim((string)$param->getType(), '?')],
            (new \ReflectionMethod($class, $name))->getParameters()
        ));
        (new CheckApiRequest($request, $map))->beforeGetInputData($resolver);
    }

    private function create(array $body, array $query = []): void
    {
        $this->check('POST', '/V1/%%{apiPath}', [], self::REPOSITORY, 'save', $body, $query);
    }

    private function update(string $id, array $data): void
    {
        $this->check(
            'PUT',
            '/V1/%%{apiPath}/:%%{pkVar}',
            ['%%{pkVar}' => $id],
            self::REPOSITORY,
            'save',
            ['%%{entityVar}' => $data],
            []
        );
    }

    public function testAcceptsTheContract(): void
    {
        $this->expectNotToPerformAssertions();
        $this->create(['%%{entityVar}' => self::VALID]);
        $this->create(['%%{entityVar}' => %%{requiredData}], ['fields' => '%%{pk}']);
        $this->update('7', self::VALID);
        $this->update('7', self::VALID + ['%%{pk}' => 7]);
    }

    #[DataProvider('refusedOnCreation')]
    public function testRefusesOnCreation(array $body, array $query = []): void
    {
        $this->expectException(InputException::class);
        $this->create($body, $query);
    }

    public static function refusedOnCreation(): array
    {
        return [
            'no wrapper' => [self::VALID],
            'unknown field' => [['%%{entityVar}' => self::VALID + ['not_a_field' => 1]]],
            'unknown field beside' => [['%%{entityVar}' => self::VALID, 'not_a_field' => 1]],
            'an id' => [['%%{entityVar}' => self::VALID + ['%%{pk}' => 7]]],
            'not an object' => [['%%{entityVar}' => 'text']],
            'parameter in the URL' => [['%%{entityVar}' => self::VALID], ['not_a_field' => '1']],
        ];
    }

    #[DataProvider('wrongTypes')]
    public function testRefusesAWrongType(array $data): void
    {
        $this->expectException(InputException::class);
        $this->create(['%%{entityVar}' => $data]);
    }

    public static function wrongTypes(): array
    {
        return [
%%{wrongTypeCases}
        ];
    }

    public function testRefusesAnotherIdThanTheUrl(): void
    {
        $this->expectException(InputException::class);
        $this->update('7', self::VALID + ['%%{pk}' => 8]);
    }

    public function testRefusesAnIdThatIsNotANumber(): void
    {
        $this->expectException(InputException::class);
        $this->check('GET', '/V1/%%{apiPath}/:%%{pkVar}', ['%%{pkVar}' => '1.5'], self::REPOSITORY, 'getById', [], []);
    }

    public function testRefusesABodyOnDelete(): void
    {
        $this->expectException(InputException::class);
        $this->check(
            'DELETE',
            '/V1/%%{apiPath}/:%%{pkVar}',
            ['%%{pkVar}' => '7'],
            self::REPOSITORY,
            'deleteById',
            ['force' => true],
            []
        );
    }

    public function testLeavesTheOtherServicesAlone(): void
    {
        $this->expectNotToPerformAssertions();
        $service = \Magento\Framework\Api\SearchCriteriaInterface::class;
        $this->check('POST', '/V1/other', [], $service, 'setPageSize', ['anything' => 1], []);
    }
%%[order

    #[DataProvider('assignments')]
    public function testAssignment(array $body, bool $accepted): void
    {
        $accepted ? $this->expectNotToPerformAssertions() : $this->expectException(InputException::class);
        $this->check(
            'PUT',
            '/V1/orders/:orderId/%%{entityPath}',
            ['orderId' => '12'],
            OrderAssignmentInterface::class,
            'assign',
            $body,
            []
        );
    }

    public static function assignments(): array
    {
        return [
            'an id' => [['%%{pkVar}' => 7], true],
            'misspelt' => [['%%{pkVar}x' => 7], false],
            'null' => [['%%{pkVar}' => null], false],
            'boolean' => [['%%{pkVar}' => true], false],
            'another order' => [['%%{pkVar}' => 7, 'orderId' => 13], false],
        ];
    }
%%]order
}
