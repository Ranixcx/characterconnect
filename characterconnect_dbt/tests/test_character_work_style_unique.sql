SELECT
    character_code,
    trait_name,
    COUNT(*) AS duplicate_count

FROM {{ ref('int_character_work_styles') }}

GROUP BY
    character_code,
    trait_name

HAVING COUNT(*) > 1