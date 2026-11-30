SELECT
    TRIM(onet_code) AS onet_code,
    TRIM(trait_name) AS trait_name,
    importance AS job_score

FROM {{ source('bronze', 'raw_occupation_scores') }}

WHERE importance IS NOT NULL
  AND NULLIF(TRIM(onet_code), '') IS NOT NULL
  AND NULLIF(TRIM(trait_name), '') IS NOT NULL