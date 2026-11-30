BEGIN;

ALTER TABLE production.fact_character_job_match

    ALTER COLUMN character_score
        TYPE NUMERIC(18,12),

    ALTER COLUMN job_score
        TYPE NUMERIC(18,12),

    ALTER COLUMN match_score
        TYPE NUMERIC(18,12);

COMMIT;