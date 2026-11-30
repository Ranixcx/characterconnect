SELECT
    character_code,
    source_posting_id,
    onet_code,
    SUM(match_score) AS compatibility_score

FROM {{ ref('fact_character_job_match_build') }}

GROUP BY
    character_code,
    source_posting_id,
    onet_code

HAVING SUM(match_score) NOT BETWEEN -1 AND 1