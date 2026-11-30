SELECT
    TRIM(character_code) AS character_code,
    trait_id,
    score AS original_score,
    score / 100.0 AS normalized_score

FROM {{ source('bronze', 'raw_character_scores') }}

WHERE score BETWEEN 0 AND 100
  AND trait_id BETWEEN 1 AND 525