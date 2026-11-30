{% macro publish_postings() %}

{% set publish_sql %}

BEGIN;

LOCK TABLE production.dim_posting
IN SHARE ROW EXCLUSIVE MODE;

-- Step 1: Close historical versions that have changed.

UPDATE production.dim_posting AS existing

SET
    valid_to = CURRENT_DATE,
    is_current = FALSE

FROM {{ ref('dim_posting_build') }} AS incoming

WHERE existing.source_posting_id = incoming.source_posting_id

    AND existing.is_current = TRUE

    AND existing.valid_from < CURRENT_DATE

    AND ROW(
        existing.title,
        existing.description,
        existing.company,
        existing.salary,
        existing.salary_currency,
        existing.city
    )

    IS DISTINCT FROM ROW(
        incoming.title,
        incoming.description,
        incoming.company,
        incoming.salary,
        incoming.salary_currency,
        incoming.city
    );


-- Step 2: Consolidate changes occurring on the same day.

UPDATE production.dim_posting AS existing

SET
    title = incoming.title,
    description = incoming.description,
    company = incoming.company,
    salary = incoming.salary,
    salary_currency = incoming.salary_currency,
    city = incoming.city

FROM {{ ref('dim_posting_build') }} AS incoming

WHERE existing.source_posting_id = incoming.source_posting_id

    AND existing.is_current = TRUE

    AND existing.valid_from = CURRENT_DATE

    AND ROW(
        existing.title,
        existing.description,
        existing.company,
        existing.salary,
        existing.salary_currency,
        existing.city
    )

    IS DISTINCT FROM ROW(
        incoming.title,
        incoming.description,
        incoming.company,
        incoming.salary,
        incoming.salary_currency,
        incoming.city
    );


-- Step 3: Insert new postings and new historical versions.

INSERT INTO production.dim_posting (
    source_posting_id,
    title,
    description,
    company,
    salary,
    salary_currency,
    city,
    valid_from,
    valid_to,
    is_current
)

SELECT
    incoming.source_posting_id,
    incoming.title,
    incoming.description,
    incoming.company,
    incoming.salary,
    incoming.salary_currency,
    incoming.city,
    CURRENT_DATE,
    NULL,
    TRUE

FROM {{ ref('dim_posting_build') }} AS incoming

WHERE NOT EXISTS (

    SELECT 1

    FROM production.dim_posting AS existing

    WHERE existing.source_posting_id =
        incoming.source_posting_id

    AND existing.is_current = TRUE

);

COMMIT;

{% endset %}

{% do run_query(publish_sql) %}

{{ log("Production posting dimension published successfully.", info=True) }}

{% endmacro %}
