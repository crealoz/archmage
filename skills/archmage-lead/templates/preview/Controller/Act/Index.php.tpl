<?php
declare(strict_types=1);

namespace %%{ns}Preview\Controller\Act;

use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\App\RequestInterface;
use Magento\Framework\Controller\Result\JsonFactory;
use Magento\Framework\Controller\ResultInterface;
use %%{ns}Preview\Model\Examples;

/**
 * Answers an action as the contract says, without doing anything
 */
class Index implements HttpPostActionInterface
{
    /**
     * @param RequestInterface $request
     * @param JsonFactory $jsonFactory
     * @param Examples $examples
     */
    public function __construct(
        private readonly RequestInterface $request,
        private readonly JsonFactory $jsonFactory,
        private readonly Examples $examples
    ) {
    }

    /**
     * @inheritdoc
     */
    public function execute(): ResultInterface
    {
        $view = (string)$this->request->getParam('view');
        $error = (string)$this->request->getParam('error');
        $data = $this->examples->get($view);
        if (in_array($error, $this->examples->errors($view, (string)$this->request->getParam('action')), true)) {
            return $this->jsonFactory->create()->setHttpResponseCode(422)->setData([
                'ok' => false,
                'error' => $error,
                'message' => (string)__('Message for the customer about: %1', $error),
            ]);
        }
        return $this->jsonFactory->create()->setData(['ok' => true, 'data' => $data]);
    }
}
