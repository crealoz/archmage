<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\ViewModel;

use %%{ns}\Test\Unit\Contract\%%{View}TestCase;
use %%{ns}\ViewModel\%%{View}Interface;

class %%{View}Test extends %%{View}TestCase
{
    /**
     * @inheritdoc
     */
    protected function viewModel(string $name, array $example): %%{View}Interface
    {
        self::fail('Build the real view model here, with its dependencies set up to show the example ' . $name);
    }
}
