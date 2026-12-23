<?php
declare(strict_types=1);

namespace %%{ns}Preview\ViewModel;

use Magento\Framework\App\RequestInterface;
use Magento\Framework\UrlInterface;
use %%{ns}\ViewModel\%%{View}Interface;
use %%{ns}Preview\Model\Examples;

class %%{View} implements %%{View}Interface
{
    /**
     * @param Examples $examples
     * @param RequestInterface $request
     * @param UrlInterface $url
     */
    public function __construct(
        private readonly Examples $examples,
        private readonly RequestInterface $request,
        private readonly UrlInterface $url
    ) {
    }

%%{fakes}

    /**
     * @inheritdoc
     */
    public function toArray(): array
    {
        return $this->example();
    }

    /**
     * @return array<string, mixed>
     */
    private function example(): array
    {
        return $this->examples->get('%%{view}');
    }

    /**
     * @param string $action
     * @return string
     */
    private function actionUrl(string $action): string
    {
        return $this->url->getUrl('%%{route}/act/index', ['_query' => array_filter([
            'view' => '%%{view}',
            'action' => $action,
            'example' => $this->request->getParam('then', $this->request->getParam('example')),
            'error' => $this->request->getParam('error'),
        ])]);
    }
}
