WITH postings AS (

    SELECT
        *,
        TRIM(
            REGEXP_REPLACE(
                LOWER(title),
                '[^a-z0-9]+',
                ' ',
                'g'
            )
        ) AS normalized_title

    FROM {{ ref('stg_job_postings') }}

),

occupations AS (

    SELECT
        onet_code,
        title AS occupation_title,
        TRIM(
            REGEXP_REPLACE(
                LOWER(title),
                '[^a-z0-9]+',
                ' ',
                'g'
            )
        ) AS normalized_title

    FROM {{ ref('stg_occupations') }}

),

mapping_rules AS (

    SELECT *
    FROM {{ ref('occupation_title_mapping') }}

),

exact_matches AS (

    SELECT
        p.source_posting_id,
        o.onet_code,
        o.occupation_title,
        'exact' AS mapping_method,
        1000 AS priority

    FROM postings p

    INNER JOIN occupations o
        ON p.normalized_title = o.normalized_title

),

rule_matches AS (

    SELECT
        p.source_posting_id,
        o.onet_code,
        o.occupation_title,
        'rule_based' AS mapping_method,
        r.priority

    FROM postings p

    INNER JOIN mapping_rules r
        ON p.normalized_title ~ r.title_pattern

    INNER JOIN occupations o
        ON r.onet_code = o.onet_code

),

all_matches AS (

    SELECT * FROM exact_matches

    UNION ALL

    SELECT * FROM rule_matches

),

ranked_matches AS (

    SELECT
        *,
        DENSE_RANK() OVER (
            PARTITION BY source_posting_id
            ORDER BY priority DESC
        ) AS match_rank

    FROM all_matches

),

best_matches AS (

    SELECT
        source_posting_id,
        MIN(onet_code) AS onet_code,
        MIN(occupation_title) AS occupation_title,
        MIN(mapping_method) AS mapping_method

    FROM ranked_matches

    WHERE match_rank = 1

    GROUP BY source_posting_id

    HAVING COUNT(DISTINCT onet_code) = 1

)

SELECT
    p.*,
    b.onet_code,
    b.occupation_title,

    COALESCE(
        b.mapping_method,
        'unmapped'
    ) AS mapping_method

FROM postings p

LEFT JOIN best_matches b
    ON p.source_posting_id = b.source_posting_id