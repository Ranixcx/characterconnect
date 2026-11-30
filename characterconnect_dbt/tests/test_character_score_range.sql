SELECT *
FROM {{ source('bronze', 'raw_character_scores') }}

WHERE score IS NULL
   OR score < 0
   OR score > 100