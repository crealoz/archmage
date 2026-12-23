<?php
declare(strict_types=1);

namespace %%{ns}\Test\Unit\Controller;

use Magento\Backend\App\Action\Context;
use Magento\Backend\Model\View\Result\Redirect;
use Magento\Backend\Model\View\Result\RedirectFactory;
use Magento\Framework\App\Action\HttpPostActionInterface;
use Magento\Framework\App\Request\Http;
use Magento\Framework\Controller\ResultFactory;
use Magento\Framework\Message\ManagerInterface;
use Magento\Framework\TestFramework\Unit\Helper\ObjectManager;
use PHPUnit\Framework\TestCase;

/** Builds an admin controller with its request, and keeps the messages it shows. */
abstract class ControllerTestCase extends TestCase
{
    protected array $success = [];
    protected array $errors = [];

    protected function controller(string $class, array $params, array $arguments): object
    {
        $request = $this->createMock(Http::class);
        $read = fn ($key = null, $default = null) => $key === null ? $params : ($params[$key] ?? $default);
        $request->method('getParam')->willReturnCallback($read);
        $request->method('getPostValue')->willReturnCallback($read);
        $request->method('getPost')->willReturnCallback($read);
        $request->method('getParams')->willReturn($params);
        $request->method('isPost')->willReturn(true);

        $redirect = $this->createMock(Redirect::class);
        foreach (['setPath', 'setUrl', 'setRefererUrl', 'setRefererOrBaseUrl'] as $method) {
            $redirect->method($method)->willReturnSelf();
        }
        $redirectFactory = $this->createMock(RedirectFactory::class);
        $redirectFactory->method('create')->willReturn($redirect);
        $resultFactory = $this->createMock(ResultFactory::class);
        $resultFactory->method('create')->willReturn($redirect);

        $messages = $this->createMock(ManagerInterface::class);
        foreach (['addSuccessMessage' => 'success', 'addErrorMessage' => 'errors', 'addExceptionMessage' => 'errors'] as $method => $list) {
            $messages->method($method)->willReturnCallback(function ($message) use ($messages, $list) {
                $this->{$list}[] = (string)($message instanceof \Throwable ? $message->getMessage() : $message);
                return $messages;
            });
        }

        $context = $this->createMock(Context::class);
        $context->method('getRequest')->willReturn($request);
        $context->method('getResultRedirectFactory')->willReturn($redirectFactory);
        $context->method('getResultFactory')->willReturn($resultFactory);
        $context->method('getMessageManager')->willReturn($messages);

        $controller = (new ObjectManager($this))->getObject($class, ['context' => $context] + $arguments);
        $this->assertInstanceOf(HttpPostActionInterface::class, $controller);
        return $controller;
    }
}
