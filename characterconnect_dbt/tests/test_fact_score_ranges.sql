SELECT *

FROM {{ ref('fact_character_job_match_build') }}

WHERE character_score IS NULL

    OR job_score IS NULL

    OR match_score IS NULL

    OR character_score NOT BETWEEN -1 AND 1

    OR job_score NOT BETWEEN -3 AND 3

    OR match_score NOT BETWEEN -1 AND 1