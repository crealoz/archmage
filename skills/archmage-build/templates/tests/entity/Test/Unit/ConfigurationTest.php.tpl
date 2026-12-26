<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit;

use PHPUnit\Framework\TestCase;

/** The names shared between XML files and classes must agree: Magento does not report it when they do not. */
class ConfigurationTest extends TestCase
{
    private const NS = '%%{nsJson}\\';
    private const FRONT = '%%{route}';

    private static function root(): string
    {
        return dirname(__DIR__, 2);
    }

    private function xml(string $file): \SimpleXMLElement
    {
        $this->assertFileExists(self::root() . '/' . $file);
        $xml = simplexml_load_file(self::root() . '/' . $file);
        $this->assertNotFalse($xml, "$file is not well-formed");
        return $xml;
    }

    private function values(\SimpleXMLElement $xml, string $xpath): array
    {
        return array_map(fn ($node) => trim((string)$node), $xml->xpath($xpath) ?: []);
    }

    private function files(string $folder, string $suffix): array
    {
        $found = [];
        if (is_dir(self::root() . "/$folder")) {
            foreach (new \RecursiveIteratorIterator(new \RecursiveDirectoryIterator(self::root() . "/$folder")) as $file) {
                if (str_ends_with($file->getFilename(), $suffix)) {
                    $found[] = $file->getPathname();
                }
            }
        }
        return $found;
    }

    private function assertRouteExists(string $path, string $where): void
    {
        [$front, $folder, $action] = array_pad(explode('/', trim($path, '/')), 3, 'index');
        if ($front !== self::FRONT) {
            return;
        }
        $action = $action === 'new' ? 'NewAction' : ucfirst($action);
        $matches = array_filter(
            $this->files('Controller/Adminhtml', '.php'),
            fn ($file) => strcasecmp(basename($file, '.php'), $action) === 0
                && strcasecmp(basename(dirname($file)), $folder) === 0
        );
        $this->assertNotEmpty($matches, "$where points at $path, which has no controller");
    }

    public function testTheGridHasItsDataSource(): void
    {
        $listing = $this->xml('view/adminhtml/ui_component/%%{component}_listing.xml');
        $source = $this->values($listing, '/listing/dataSource/@name');
        $this->assertCount(1, $source);
        $di = $this->xml('etc/di.xml');
        $class = $this->values($di, "//argument[@name='collections']/item[@name='{$source[0]}']");
        $this->assertCount(1, $class, "{$source[0]} is not registered in etc/di.xml");
        $virtual = $this->values($di, '//virtualType/@name');
        $this->assertTrue(in_array($class[0], $virtual, true) || class_exists($class[0]), "{$class[0]} does not exist");
    }

    public function testTheFormHasItsDataProvider(): void
    {
        $form = $this->xml('view/adminhtml/ui_component/%%{component}_form.xml');
        $class = $this->values($form, '/form/dataSource/dataProvider/@class');
        $this->assertCount(1, $class);
        $this->assertTrue(class_exists($class[0]), "{$class[0]} does not exist");
        foreach ([%%{fieldNames}] as $field) {
            $this->assertNotEmpty($form->xpath("//field[@name='$field']"), "no field $field");
        }
        foreach ($this->values($form, '//buttons/button/@class') as $button) {
            $this->assertTrue(class_exists($button), "$button does not exist");
        }
    }

    public function testEveryPermissionIsDeclared(): void
    {
        $declared = $this->values($this->xml('etc/acl.xml'), '//resource/@id');
        foreach (['%%{entity}', '%%{entity}_save', '%%{entity}_delete'] as $id) {
            $this->assertContains("%%{module}::$id", $declared);
        }
        $used = array_merge(
            $this->values($this->xml('etc/adminhtml/menu.xml'), '//add/@resource'),
            $this->values($this->xml('etc/webapi.xml'), '//resource/@ref')
        );
        foreach ($this->files('view/adminhtml/ui_component', '.xml') as $file) {
            $used = array_merge($used, $this->values(simplexml_load_file($file), '//aclResource'));
        }
        $controllers = $this->files('Controller/Adminhtml', '.php');
        $this->assertNotEmpty($controllers);
        foreach ($controllers as $file) {
            $class = self::NS . str_replace('/', '\\', substr($file, strlen(self::root()) + 1, -4));
            if (!(new \ReflectionClass($class))->isAbstract()) {
                $this->assertNotSame('Magento_Backend::admin', $class::ADMIN_RESOURCE, "$class has no resource");
                $used[] = $class::ADMIN_RESOURCE;
            }
        }
        foreach (array_filter($used, fn ($id) => str_starts_with($id, '%%{module}::')) as $id) {
            $this->assertContains($id, $declared, "$id is not in etc/acl.xml");
        }
    }

    public function testEveryAdminUrlHasAController(): void
    {
        $this->assertContains(self::FRONT, $this->values($this->xml('etc/adminhtml/routes.xml'), '//route/@frontName'));
        $actions = $this->values($this->xml('etc/adminhtml/menu.xml'), '//add/@action');
        $this->assertNotEmpty($actions);
        foreach ($actions as $action) {
            $this->assertRouteExists($action, 'menu.xml');
        }
        foreach ($this->files('view/adminhtml/ui_component', '.xml') as $file) {
            foreach ($this->values(simplexml_load_file($file), '//*[@path]/@path') as $path) {
                $this->assertRouteExists($path, basename($file));
            }
        }
        foreach (array_merge($this->files('.', '.php'), $this->files('view', '.phtml')) as $file) {
            if (!str_contains($file, '/Test/') && preg_match_all("#['\"](" . self::FRONT . "/\w+/\w+)/?['\"]#", file_get_contents($file), $m)) {
                foreach ($m[1] as $path) {
                    $this->assertRouteExists($path, basename($file));
                }
            }
        }
    }

    public function testLayoutsAndTemplatesExist(): void
    {
        foreach (['%%{route}_%%{entityUrl}_index' => '%%{component}_listing', '%%{route}_%%{entityUrl}_edit' => '%%{component}_form'] as $handle => $component) {
            $this->assertContains($component, $this->values($this->xml("view/adminhtml/layout/$handle.xml"), '//uiComponent/@name'));
        }
    }

    public function testEveryApiRouteHasItsServiceAndImplementation(): void
    {
        $webapi = $this->xml('etc/webapi.xml');
        $routes = [];
        foreach ($webapi->route as $route) {
            $routes[] = $route['method'] . ' ' . $route['url'];
            $class = ltrim((string)$route->service['class'], '\\');
            $this->assertTrue(method_exists($class, (string)$route->service['method']), "$class::{$route->service['method']}");
            $this->assertNotContains('anonymous', $this->values($route, './/resource/@ref'));
        }
        foreach ([
            'GET /V1/%%{apiPath}/:%%{pkVar}', 'PUT /V1/%%{apiPath}/:%%{pkVar}', 'DELETE /V1/%%{apiPath}/:%%{pkVar}',
            'POST /V1/%%{apiPath}', 'GET /V1/%%{apiPath}/search',
%%[order
            'PUT /V1/orders/:orderId/%%{entityPath}', 'DELETE /V1/orders/:orderId/%%{entityPath}',
%%]order
        ] as $expected) {
            $this->assertContains($expected, $routes);
        }
        $preferences = $this->values($this->xml('etc/di.xml'), '//preference/@for');
        foreach ($this->files('Api', 'Interface.php') as $file) {
            $interface = self::NS . str_replace('/', '\\', substr($file, strlen(self::root()) + 1, -4));
            $this->assertContains($interface, array_map(fn ($name) => ltrim($name, '\\'), $preferences));
        }
    }

    public function testTheSchemaCoversTheOrderAndItsGrid(): void
    {
        $schema = $this->xml('etc/db_schema.xml');
        $whitelist = json_decode((string)file_get_contents(self::root() . '/etc/db_schema_whitelist.json'), true);
        foreach ($schema->table as $table) {
            foreach ($table->column as $column) {
                $this->assertTrue(
                    $whitelist[(string)$table['name']]['column'][(string)$column['name']] ?? false,
                    "{$table['name']}.{$column['name']} is not in the whitelist"
                );
            }
        }
    }
%%[order

    public function testTheOrderPageHasItsTemplate(): void
    {
        $templates = $this->values($this->xml('view/adminhtml/layout/sales_order_view.xml'), '//block/@template');
        $this->assertNotEmpty($templates);
        foreach ($templates as $template) {
            $this->assertFileExists(self::root() . '/view/adminhtml/templates/' . explode('::', $template)[1]);
        }
    }

    public function testTheOrderHasTheValueInTheApi(): void
    {
        $this->assertContains('%%{module}::order_assign', $this->values($this->xml('etc/acl.xml'), '//resource/@id'));
        $this->assertSame(
            ['int'],
            $this->values(
                $this->xml('etc/extension_attributes.xml'),
                "//extension_attributes[@for='Magento\\Sales\\Api\\Data\\OrderInterface']/attribute[@code='%%{pk}']/@type"
            )
        );
    }

    public function testTheOrderAndItsGridHaveTheColumn(): void
    {
        $schema = $this->xml('etc/db_schema.xml');
        foreach (['sales_order', 'sales_order_grid'] as $table) {
            $this->assertNotEmpty($schema->xpath("table[@name='$table']/column[@name='%%{pk}']"));
            $this->assertSame(
                ['SET NULL'],
                $this->values($schema, "table[@name='$table']/constraint[@referenceTable='%%{table}']/@onDelete")
            );
        }
        $this->assertNotEmpty(
            $this->values(
                $this->xml('etc/di.xml'),
                "//*[@name='Magento\\Sales\\Model\\ResourceModel\\Order\\Grid']//argument[@name='columns']/item[@name='%%{pk}']"
            ),
            'the column is lost when Magento rebuilds the grid row'
        );
    }

    public function testTheOrderGridHasTheColumnAndTheMassAction(): void
    {
        $grid = $this->xml('view/adminhtml/ui_component/sales_order_grid.xml');
        $this->assertNotEmpty($grid->xpath("//columns[@name='sales_order_columns']/*[@name='%%{pk}']"));
        $this->assertNotEmpty($grid->xpath("//massaction/action[@name='assign_%%{entity}']"));
        foreach ($this->values($grid, '//options/@class | //actions/@class') as $class) {
            $this->assertTrue(class_exists($class), "$class does not exist");
        }
    }
%%]order
}
