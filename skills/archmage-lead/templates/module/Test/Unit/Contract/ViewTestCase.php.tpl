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

    /** What the customer reads when something is refused */
    public const MESSAGES = %%{messages};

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

    /**
     * Green once each translation file of the module has every message
     */
    public function testMessagesCanBeTranslated(): void
    {
        $folder = dirname(__DIR__, 3) . '/i18n';
        $missing = [];
        foreach (glob($folder . '/*.csv') ?: [$folder . '/en_US.csv'] as $file) {
            $rows = is_file($file) ? file($file, FILE_IGNORE_NEW_LINES) : [];
            $known = array_map(static fn (string $row): string => (string)str_getcsv($row, ',', '"', '')[0], $rows);
            foreach (array_diff(self::MESSAGES, $known) as $message) {
                $missing[] = basename($file) . ': ' . $message;
            }
        }
        self::assertSame([], $missing);
    }
}
