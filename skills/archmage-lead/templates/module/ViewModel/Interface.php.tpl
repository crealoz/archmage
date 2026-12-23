<?php
declare(strict_types=1);

namespace %%{ns}\ViewModel;

use Magento\Framework\View\Element\Block\ArgumentInterface;

/**
 * %%{where}
 *
 * Written from archmage-contract.json: change the contract, not this file.
 */
interface %%{View}Interface extends ArgumentInterface
{
%%{constants}

%%{methods}

    /**
     * State and data, under the names of the contract: for a script, and for the answer of an action
     *
     * @return array<string, mixed>
     */
    public function toArray(): array;
}
