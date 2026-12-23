<?php
declare(strict_types=1);

namespace %%{ns}\Api\Data;

/**
 * @api
 */
interface %%{Entity}Interface
{
    public const %%{PK} = '%%{pk}';
%%{fieldConstants}
    public const CREATED_AT = 'created_at';
    public const UPDATED_AT = 'updated_at';

    /**
     * Get id
     *
     * @return int|null
     */
    public function get%%{Pk}(): ?int;

    /**
     * Set id
     *
     * @param int|null $%%{pkVar}
     * @return $this
     */
    public function set%%{Pk}(?int $%%{pkVar}): self;

%%{interfaceAccessors}

    /**
     * Get creation date
     *
     * @return string|null
     */
    public function getCreatedAt(): ?string;

    /**
     * Get last update date
     *
     * @return string|null
     */
    public function getUpdatedAt(): ?string;
}
