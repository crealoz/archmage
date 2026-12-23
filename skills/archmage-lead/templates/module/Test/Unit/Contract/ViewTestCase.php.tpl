<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Contract;

use PHPUnit\Framework\TestCase;
use %%{ns}\ViewModel\%%{View}Interface;

/**
 * Written from archmage-contract.json: change the contract, not this file.
 */
abstract class %%{View}TestCase extends TestCase
{
    public const EXAMPLES = %%{examples};

    /**
     * The real view model, its dependencies set up so that it shows this example
     *
     * @param string $name
     * @param array<string, mixed> $example
     * @return %%{View}Interface
     */
    abstract protected function viewModel(string $name, array $example): %%{View}Interface;

    /**
     * @return array<string, array<int, mixed>>
     */
    public static function examples(): array
    {
        $cases = [];
        foreach (self::EXAMPLES as $name => $example) {
            $cases[$name] = [$name, $example];
        }
        return $cases;
    }

    /**
     * @param string $name
     * @param array<string, mixed> $example
     * @dataProvider examples
     */
    public function testShowsTheExample(string $name, array $example): void
    {
        $viewModel = $this->viewModel($name, $example);
        self::assertStringNotContainsString('Preview', $viewModel::class, 'Test the real view model, not the fake one');
        self::assertSame($example, [
%%{getters}
        ]);
        self::assertSame($example, $viewModel->toArray());
%%{urls}
    }
}
