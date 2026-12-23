<?php
/** @var \Magento\Backend\Block\Template $block */
/** @var \Magento\Framework\Escaper $escaper */
/** @var \%%{ns}\ViewModel\Order%%{Entity} $viewModel */
$viewModel = $block->getData('view_model');
$currentId = $viewModel->getCurrentId();
?>
<section class="admin__page-section">
    <div class="admin__page-section-title">
        <span class="title"><?= $escaper->escapeHtml(__('%%{labelPhp}')) ?></span>
    </div>
    <div class="admin__page-section-content">
        <form action="<?= $escaper->escapeUrl($viewModel->getSaveUrl()) ?>" method="post">
            <?= $block->getBlockHtml('formkey') ?>
            <input type="hidden" name="order_id" value="<?= (int)$viewModel->getOrderId() ?>"/>
            <select name="%%{pk}" class="admin__control-select"
                    aria-label="<?= $escaper->escapeHtmlAttr(__('%%{labelPhp}')) ?>"
                    <?= $viewModel->canAssign() ? '' : 'disabled' ?>>
                <option value=""><?= $escaper->escapeHtml(__('None')) ?></option>
                <?php foreach ($viewModel->getOptions() as $option): ?>
                    <option value="<?= (int)$option['value'] ?>"<?= (int)$option['value'] === $currentId ? ' selected' : '' ?>>
                        <?= $escaper->escapeHtml($option['label']) ?>
                    </option>
                <?php endforeach; ?>
            </select>
            <?php if ($viewModel->canAssign()): ?>
                <button type="submit" class="action-default"><?= $escaper->escapeHtml(__('Assign')) ?></button>
            <?php endif; ?>
        </form>
    </div>
</section>
