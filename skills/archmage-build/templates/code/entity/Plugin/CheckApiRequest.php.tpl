<?php
declare(strict_types=1);

namespace %%{ns}\Plugin;

use Magento\Framework\Api\SimpleDataObjectConverter;
use Magento\Framework\Exception\InputException;
use Magento\Framework\Reflection\MethodsMap;
use Magento\Framework\Webapi\Rest\Request;
use Magento\Webapi\Controller\Rest\InputParamsResolver;

/**
 * Refuse the REST requests that do not follow the service interfaces of this module.
 *
 * Magento ignores the parameters it does not know and converts wrong types ("maybe" becomes false): a typing error in
 * a request then changes data and answers 200.
 */
class CheckApiRequest
{
    private const SERVICES = '%%{ns}\Api\\';
    private const ID = '%%{pk}';
    /** Query parameters Magento handles on every route */
    private const COMMON = ['fields' => true];

    /**
     * @param Request $request
     * @param MethodsMap $methodsMap
     */
    public function __construct(
        private readonly Request $request,
        private readonly MethodsMap $methodsMap
    ) {
    }

    /**
     * Runs after the authorization check and before Magento converts anything
     *
     * @param InputParamsResolver $subject
     * @return void
     * @throws InputException
     */
    public function beforeGetInputData(InputParamsResolver $subject): void
    {
        $route = $subject->getRoute();
        if (!str_starts_with(ltrim($route->getServiceClass(), '\\'), self::SERVICES)) {
            return;
        }
        $expected = [];
        foreach ($this->methodsMap->getMethodParams($route->getServiceClass(), $route->getServiceMethod()) as $param) {
            $expected[$this->snake($param['name'])] = ltrim($param['type'], '\\');
        }
        $id = null;
        preg_match_all('/:(\w+)/', $route->getRoutePath(), $inPath);
        foreach ($inPath[1] as $name) {
            $value = $this->request->getParam($name);
            $key = $this->snake($name);
            if (isset($expected[$key])) {
                $this->checkValue($name, $value, $expected[$key], null);
                unset($expected[$key]);
            }
            $id = $key === self::ID ? $value : $id;
        }

        $query = array_diff_key((array)$this->request->getQueryValue(), self::COMMON);
        $method = $this->request->getHttpMethod();
        if ($method === Request::HTTP_METHOD_POST || $method === Request::HTTP_METHOD_PUT) {
            $this->checkFields($query, [], $id);
            $this->checkFields($this->request->getBodyParams(), $expected, $id);
            return;
        }
        if (trim((string)$this->request->getContent()) !== '') {
            throw new InputException(__('This request does not take a body.'));
        }
        $this->checkFields($query, $expected, $id);
    }

    /**
     * Every field must be expected, sent once, and of the right type
     *
     * @param array $data
     * @param string[] $expected type by name; a leading "?" means null is accepted
     * @param string|null $id id in the URL
     * @return void
     * @throws InputException
     */
    private function checkFields(array $data, array $expected, ?string $id): void
    {
        $seen = [];
        foreach ($data as $name => $value) {
            $key = $this->snake((string)$name);
            if (!isset($expected[$key])) {
                throw new InputException(__('"%1" is not supported. Correct the field name and try again.', $name));
            }
            if (isset($seen[$key])) {
                throw new InputException(__('"%1" is sent twice.', $name));
            }
            $seen[$key] = true;
            $this->checkValue((string)$name, $value, $expected[$key], $id);
        }
    }

    /**
     * Accept only what converts without loss. Numbers and booleans may be text: XML and URLs have nothing else.
     *
     * @param string $name
     * @param mixed $value
     * @param string $type
     * @param string|null $id
     * @return void
     * @throws InputException
     */
    private function checkValue(string $name, $value, string $type, ?string $id): void
    {
        if ($value === null && $type[0] === '?') {
            return;
        }
        $type = ltrim($type, '?');
        if (str_starts_with($type, self::SERVICES)) {
            if (is_array($value)) {
                $this->checkObject($value, $type, $id);
                return;
            }
            $valid = false;
        } else {
            $valid = match ($type) {
                'int' => (is_int($value) || is_string($value)) && filter_var($value, FILTER_VALIDATE_INT) !== false,
                'float' => !is_bool($value) && is_numeric($value),
                'bool' => in_array($value, [true, false, 0, 1, '0', '1', 'true', 'false'], true),
                'string' => is_string($value),
                default => true, // a Magento type, such as the search criteria: Magento checks its fields
            };
        }
        if (!$valid) {
            throw new InputException(__('The value of "%1" is invalid. The "%2" type was expected.', $name, $type));
        }
    }

    /**
     * Check a data object against the setters of its interface
     *
     * @param array $data
     * @param string $interface
     * @param string|null $id
     * @return void
     * @throws InputException
     */
    private function checkObject(array $data, string $interface, ?string $id): void
    {
        $expected = [];
        foreach ((new \ReflectionClass($interface))->getMethods() as $method) {
            if (str_starts_with($method->getName(), 'set') && $method->getNumberOfParameters() === 1) {
                $type = (string)$method->getParameters()[0]->getType();
                $expected[$this->snake(lcfirst(substr($method->getName(), 3)))] = $type ?: 'mixed';
            }
        }
        $this->checkFields($data, $expected, $id);
        foreach ($data as $name => $value) {
            // Creating must not overwrite, updating must not reach another one than the URL says.
            if ($this->snake((string)$name) === self::ID && $value !== null && (string)$value !== (string)$id) {
                throw new InputException(__('"%1" must be the one in the URL, and is not accepted on creation.', $name));
            }
        }
    }

    /**
     * Magento accepts both forms of a name
     *
     * @param string $name
     * @return string
     */
    private function snake(string $name): string
    {
        return SimpleDataObjectConverter::camelCaseToSnakeCase($name);
    }
}
