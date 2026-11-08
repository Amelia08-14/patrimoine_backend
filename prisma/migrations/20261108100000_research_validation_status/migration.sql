-- Validation des recherches confiées par l'administration (08/11/2026).
ALTER TABLE `entrusted_research`
    ADD COLUMN `status` ENUM('PENDING', 'VALIDATED', 'REJECTED') NOT NULL DEFAULT 'PENDING',
    ADD COLUMN `statusReason` TEXT NULL,
    ADD COLUMN `validatedAt` DATETIME(3) NULL;

-- Les recherches existantes étaient déjà publiques : elles restent visibles.
UPDATE `entrusted_research` SET `status` = 'VALIDATED', `validatedAt` = `createdAt`;

CREATE INDEX `entrusted_research_status_idx` ON `entrusted_research`(`status`);
