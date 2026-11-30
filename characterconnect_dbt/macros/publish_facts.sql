{% macro publish_facts() %}

{% set publish_sql %}

BEGIN;

LOCK TABLE production.fact_character_job_match
IN SHARE ROW EXCLUSIVE MODE;

CREATE TEMP TABLE resolved_facts
ON COMMIT DROP AS

SELECT
    characters.character_key,
    dates.date_key,
    postings.posting_key,
    occupations.occupation_key,
    traits.trait_key,

    facts.character_score,
    facts.job_score,
    facts.match_score

FROM {{ ref('fact_character_job_match_build') }} AS facts

LEFT JOIN production.dim_character AS characters

    ON facts.character_code = characters.source_code

LEFT JOIN production.dim_occupation AS occupations

    ON facts.onet_code = occupations.onet_code

    AND occupations.is_current = TRUE

LEFT JOIN production.dim_posting AS postings

    ON facts.source_posting_id = postings.source_posting_id

    AND postings.is_current = TRUE

LEFT JOIN production.dim_trait AS traits

    ON facts.trait_name = traits.name

LEFT JOIN production.dim_date AS dates

    ON dates.full_date = CURRENT_DATE;


DO $validation$

BEGIN

    IF NOT EXISTS (
        SELECT 1 FROM resolved_facts
    ) THEN

        RAISE EXCEPTION
            'Fact publication aborted: no records';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM resolved_facts

        WHERE character_key IS NULL

            OR date_key IS NULL

            OR posting_key IS NULL

            OR occupation_key IS NULL

            OR trait_key IS NULL

            OR character_score IS NULL

            OR job_score IS NULL

            OR match_score IS NULL

    ) THEN

        RAISE EXCEPTION
            'Fact publication aborted: missing dimension keys or scores';

    END IF;


    IF (
        SELECT COUNT(*) FROM resolved_facts
    ) <> (
        SELECT COUNT(*)
        FROM {{ ref('fact_character_job_match_build') }}
    ) THEN

        RAISE EXCEPTION
            'Fact publication aborted: unexpected record count';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM resolved_facts

        GROUP BY
            character_key,
            date_key,
            posting_key,
            occupation_key,
            trait_key

        HAVING COUNT(*) > 1

    ) THEN

        RAISE EXCEPTION
            'Fact publication aborted: duplicate grain';

    END IF;

END;

$validation$;


-- Remove obsolete records from today's snapshot only.
-- Historical snapshots remain untouched.

DELETE FROM production.fact_character_job_match AS existing

WHERE existing.date_key = (

    SELECT date_key

    FROM production.dim_date

    WHERE full_date = CURRENT_DATE

)

AND NOT EXISTS (

    SELECT 1

    FROM resolved_facts AS incoming

    WHERE incoming.character_key = existing.character_key

        AND incoming.date_key = existing.date_key

        AND incoming.posting_key = existing.posting_key

        AND incoming.occupation_key = existing.occupation_key

        AND incoming.trait_key = existing.trait_key

);


-- Insert new records and update changed records.

INSERT INTO production.fact_character_job_match AS existing (

    character_key,
    date_key,
    posting_key,
    occupation_key,
    trait_key,
    character_score,
    job_score,
    match_score

)

SELECT
    character_key,
    date_key,
    posting_key,
    occupation_key,
    trait_key,
    character_score,
    job_score,
    match_score

FROM resolved_facts

ON CONFLICT (

    character_key,
    date_key,
    posting_key,
    occupation_key,
    trait_key

)

DO UPDATE SET

    character_score = EXCLUDED.character_score,

    job_score = EXCLUDED.job_score,

    match_score = EXCLUDED.match_score

WHERE ROW(

    existing.character_score,
    existing.job_score,
    existing.match_score

) IS DISTINCT FROM ROW(

    EXCLUDED.character_score,
    EXCLUDED.job_score,
    EXCLUDED.match_score

);


DO $verification$

BEGIN

    IF (

        SELECT COUNT(*)

        FROM production.fact_character_job_match

        WHERE date_key = (

            SELECT date_key

            FROM production.dim_date

            WHERE full_date = CURRENT_DATE

        )

    ) <> (

        SELECT COUNT(*) FROM resolved_facts

    ) THEN

        RAISE EXCEPTION
            'Fact publication aborted: final count mismatch';

    END IF;

END;

$verification$;

COMMIT;

{% endset %}

{% do run_query(publish_sql) %}

{{ log("Production fact snapshot published successfully.", info=True) }}

{% endmacro %}