<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Action;

use %%{ns}\Test\Unit\Contract\%%{View}%%{Action}TestCase;

class %%{View}%%{Action}Test extends %%{View}%%{Action}TestCase
{
    /**
     * @inheritdoc
     */
    protected function act(?string $error): array
    {
        self::fail('Run the real controller here: ' . ($error ?? 'success'));
    }
}
