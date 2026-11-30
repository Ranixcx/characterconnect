SELECT
    TRIM(character_code) AS character_code,
    TRIM(name) AS name,
    TRIM(work_code) AS work_code,
    TRIM(work_name) AS movie_title

FROM {{ source('bronze', 'raw_characters') }}

WHERE character_code IS NOT NULL
  AND NULLIF(TRIM(name), '') IS NOT NULL