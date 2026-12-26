<?php
declare(strict_types=1);

namespace %%{ns}Preview\Controller\Sheet;

use Magento\Framework\App\Action\HttpGetActionInterface;
use Magento\Framework\App\RequestInterface;
use Magento\Framework\Controller\Result\RawFactory;
use Magento\Framework\Controller\ResultInterface;
use Magento\Framework\Escaper;
use Magento\Framework\UrlInterface;
use %%{ns}Preview\Model\Examples;

/**
 * All the examples of a view, side by side, in frames of a real width: a headless Chrome window is never
 * narrower than 500 pixels, its narrow screenshots are cut.
 *
 * ?view=...            all its examples; &example=a,b for some of them; &template=, &error=, &then= go to the frames
 * &width=390,1280      widths of the frames; &height=600
 * &do=fill|#text|Zoe;click|button    played in each frame once it is loaded
 * ?url=/some/page      a real page of the shop instead of a view
 */
class Index implements HttpGetActionInterface
{
    /**
     * @param RequestInterface $request
     * @param RawFactory $rawFactory
     * @param Examples $examples
     * @param UrlInterface $url
     * @param Escaper $escaper
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly RawFactory $rawFactory,
        private readonly Examples $examples,
        private readonly UrlInterface $url,
        private readonly Escaper $escaper
    ) {
    }

    /**
     * @inheritdoc
     */
    public function execute(): ResultInterface
    {
        $widths = array_filter(array_map('intval', explode(',', (string)$this->request->getParam('width', '390,1280'))));
        $height = (int)$this->request->getParam('height', 600);
        $html = '';
        foreach ($this->pages() as $title => $url) {
            foreach ($widths as $width) {
                $html .= sprintf(
                    '<figure><figcaption>%s, %d px</figcaption><iframe src="%s" width="%d" height="%d"></iframe></figure>',
                    $this->escaper->escapeHtml($title),
                    $width,
                    $this->escaper->escapeHtmlAttr($url),
                    $width,
                    $height
                );
            }
        }
        $steps = array_map(
            static fn (string $step): array => explode('|', $step, 3),
            array_filter(explode(';', (string)$this->request->getParam('do')))
        );
        return $this->rawFactory->create()->setHeader('Cache-Control', 'no-store', true)->setContents(
            '<!doctype html><meta charset="utf-8"><title>Preview</title><style>body{font:14px sans-serif;margin:8px}'
            . 'figure{display:inline-block;margin:0 12px 12px 0;vertical-align:top}iframe{border:1px solid #999}</style>'
            . $html . '<script>const steps = ' . json_encode($steps, JSON_HEX_TAG | JSON_HEX_AMP) . ';' . <<<'JS'
document.querySelectorAll('iframe').forEach((frame) => frame.addEventListener('load', async () => {
    for (const [what, selector, value] of steps) {
        await new Promise((resolve) => setTimeout(resolve, 1500));
        const page = frame.contentWindow;
        const element = page.document.querySelector(selector);
        if (!element) {
            frame.before('NOT FOUND: ' + selector);
            return;
        }
        if (what === 'fill') {
            element.value = value;
            element.dispatchEvent(new page.Event('input', {bubbles: true}));
            element.dispatchEvent(new page.Event('change', {bubbles: true}));
        } else {
            element.click();
        }
    }
}, {once: true}));
JS
            . '</script>'
        );
    }

    /**
     * Title and URL of each page to show
     *
     * @return array<string, string>
     */
    private function pages(): array
    {
        $view = (string)$this->request->getParam('view');
        $path = (string)$this->request->getParam('url');
        $names = $this->examples->names($view, (string)$this->request->getParam('example'));
        if (preg_match('#^/(?!/)#', $path)) {
            return [$path => $path];
        }
        $pages = [];
        foreach ($names as $name) {
            $pages[$name] = $this->url->getUrl('%%{route}', ['_query' => array_filter([
                'view' => $view,
                'example' => $name,
                'template' => $this->request->getParam('template'),
                'error' => $this->request->getParam('error'),
                'then' => $this->request->getParam('then'),
                '___store' => $this->request->getParam('___store'),
            ])]);
        }
        return $pages;
    }
}
