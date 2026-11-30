SELECT
    character_code,
    source_posting_id,
    onet_code,
    trait_name,
    COUNT(*) AS duplicate_count

FROM {{ ref('fact_character_job_match_build') }}

GROUP BY
    character_code,
    source_posting_id,
    onet_code,
    trait_name

HAVING COUNT(*) > 1