
WITH mapped_postings AS (

    SELECT *

    FROM {{ ref('int_posting_occupation') }}

    WHERE onet_code IS NOT NULL

),

scored_postings AS (

    SELECT
        *,

        (
            CASE
                WHEN description IS NOT NULL THEN 1
                ELSE 0
            END

            + CASE
                WHEN company IS NOT NULL THEN 1
                ELSE 0
            END

            + CASE
                WHEN salary_midpoint IS NOT NULL
                    AND salary_currency IS NOT NULL
                    AND salary_unit IS NOT NULL
                THEN 1
                ELSE 0
            END

            + CASE
                WHEN location IS NOT NULL THEN 1
                ELSE 0
            END

            + CASE
                WHEN job_url IS NOT NULL THEN 1
                ELSE 0
            END

            + CASE
                WHEN jsonb_array_length(skills) > 0 THEN 1
                ELSE 0
            END

            + CASE
                WHEN experience_level IS NOT NULL THEN 1
                ELSE 0
            END

            + CASE
                WHEN work_arrangement IS NOT NULL THEN 1
                ELSE 0
            END

        ) AS completeness_score

    FROM mapped_postings

),

ranked_postings AS (

    SELECT
        *,

        ROW_NUMBER() OVER (

            PARTITION BY onet_code

            ORDER BY
                completeness_score DESC,
                date_posted DESC NULLS LAST,
                ingested_at DESC,
                source_posting_id ASC

        ) AS posting_rank

    FROM scored_postings

)

SELECT *

FROM ranked_postings

WHERE posting_rank = 1
