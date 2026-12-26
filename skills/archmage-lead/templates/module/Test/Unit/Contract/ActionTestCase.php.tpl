<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Contract;

use PHPUnit\Framework\TestCase;

/**
 * POST `%%{action}` of %%{view}. It receives form_key and:
%%{inputs}
 *
 * Written from archmage-contract.json: change the contract, not this file.
 */
abstract class %%{View}%%{Action}TestCase extends TestCase
{
    public const ERRORS = %%{errors};

    /**
     * Run the real controller so that it succeeds (null) or ends in this error
     *
     * @param string|null $error
     * @return array{0: int, 1: array<string, mixed>} HTTP status and decoded JSON body
     */
    abstract protected function act(?string $error): array;

    public function testAnswersWithTheNewData(): void
    {
        [$status, $body] = $this->act(null);
        self::assertSame(200, $status);
        self::assertSame(['ok', 'data'], array_keys($body));
        self::assertTrue($body['ok']);
        self::assertSame(array_keys(current(%%{View}TestCase::EXAMPLES)), array_keys($body['data']));
    }
%%[errors

    /**
     * @return array<string, array<int, string>>
     */
    public static function errors(): array
    {
        return array_combine(self::ERRORS, array_map(static fn (string $error): array => [$error], self::ERRORS));
    }

    /**
     * @param string $error
     * @dataProvider errors
     */
    public function testNamesTheError(string $error): void
    {
        [$status, $body] = $this->act($error);
        self::assertGreaterThanOrEqual(400, $status);
        self::assertLessThan(500, $status);
        self::assertSame(['ok', 'error', 'message'], array_keys($body));
        self::assertFalse($body['ok']);
        self::assertSame($error, $body['error']);
        self::assertNotSame('', trim((string)$body['message']), 'The customer reads this message');
    }
%%]errors
}
