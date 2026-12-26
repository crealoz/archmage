<?php
declare(strict_types=1);

namespace %%{ns}Preview\Model;

use Magento\Framework\App\RequestInterface;
use Magento\Framework\App\State;
use Magento\Framework\Exception\NotFoundException;

class Examples
{
    private const EXAMPLES = %%{examples};

    private const ACTIONS = %%{answers};

    /**
     * @param RequestInterface $request
     * @param State $state
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly State $state
    ) {
    }

    /**
     * The example asked for in the URL, else the first one
     *
     * @param string $view
     * @return array<string, mixed>
     * @throws NotFoundException
     */
    public function get(string $view): array
    {
        $this->names($view);
        if (!isset(self::EXAMPLES[$view])) {
            throw new NotFoundException(__('Views: %1', implode(', ', array_keys(self::EXAMPLES))));
        }
        return self::EXAMPLES[$view][(string)$this->request->getParam('example')] ?? current(self::EXAMPLES[$view]);
    }

    /**
     * Names of the examples of a view, all of them or the ones listed
     *
     * @param string $view
     * @param string $only
     * @return string[]
     * @throws NotFoundException
     */
    public function names(string $view, string $only = ''): array
    {
        if ($this->state->getMode() !== State::MODE_DEVELOPER) {
            throw new NotFoundException(__('The preview works in developer mode only.'));
        }
        $names = array_keys(self::EXAMPLES[$view] ?? []);
        return $only === '' ? $names : array_values(array_intersect($names, explode(',', $only)));
    }

    /**
     * Errors an action can answer, with their message
     *
     * @param string $view
     * @param string $action
     * @return array<string, string>
     */
    public function errors(string $view, string $action): array
    {
        return self::ACTIONS[$view][$action] ?? [];
    }
}
