SELECT
    TRIM(onet_trait) AS onet_trait,
    trait_id,
    sim_to_high,
    sim_to_low,
    method

FROM {{ source('bronze', 'raw_similarity') }}

WHERE sim_to_high BETWEEN -1 AND 1
  AND sim_to_low BETWEEN -1 AND 1
  AND trait_id BETWEEN 1 AND 525
  AND method IS NOT NULL
  AND UPPER(TRIM(method)) <> 'RANDOM-TEST'