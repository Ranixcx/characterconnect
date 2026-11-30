SELECT
    TRIM(onet_code) AS onet_code,
    TRIM(title) AS title

FROM {{ source('bronze', 'raw_occupations') }}

WHERE onet_code IS NOT NULL
  AND NULLIF(TRIM(title), '') IS NOT NULL