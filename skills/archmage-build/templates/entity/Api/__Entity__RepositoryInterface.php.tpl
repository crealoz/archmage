<?php
declare(strict_types=1);

namespace %%{ns}\Api;

use Magento\Framework\Api\SearchCriteriaInterface;
use %%{ns}\Api\Data\%%{Entity}Interface;
use %%{ns}\Api\Data\%%{Entity}SearchResultsInterface;

/**
 * @api
 */
interface %%{Entity}RepositoryInterface
{
    /**
     * Validate and save
     *
     * @param \%%{ns}\Api\Data\%%{Entity}Interface $%%{entityVar}
     * @return \%%{ns}\Api\Data\%%{Entity}Interface
     * @throws \Magento\Framework\Exception\LocalizedException
     */
    public function save(%%{Entity}Interface $%%{entityVar}): %%{Entity}Interface;

    /**
     * Get by id
     *
     * @param int $%%{pkVar}
     * @return \%%{ns}\Api\Data\%%{Entity}Interface
     * @throws \Magento\Framework\Exception\NoSuchEntityException
     */
    public function getById(int $%%{pkVar}): %%{Entity}Interface;

    /**
     * Search
     *
     * @param \Magento\Framework\Api\SearchCriteriaInterface $searchCriteria
     * @return \%%{ns}\Api\Data\%%{Entity}SearchResultsInterface
     */
    public function getList(SearchCriteriaInterface $searchCriteria): %%{Entity}SearchResultsInterface;

    /**
     * Delete
     *
     * @param \%%{ns}\Api\Data\%%{Entity}Interface $%%{entityVar}
     * @return bool
     * @throws \Magento\Framework\Exception\CouldNotDeleteException
     */
    public function delete(%%{Entity}Interface $%%{entityVar}): bool;

    /**
     * Delete by id
     *
     * @param int $%%{pkVar}
     * @return bool
     * @throws \Magento\Framework\Exception\NoSuchEntityException
     * @throws \Magento\Framework\Exception\CouldNotDeleteException
     */
    public function deleteById(int $%%{pkVar}): bool;
}
