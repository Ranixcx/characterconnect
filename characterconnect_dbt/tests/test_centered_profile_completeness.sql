SELECT
    character_code,

    COUNT(*) AS work_style_count,

    COUNT(DISTINCT trait_name) AS distinct_work_styles

FROM {{ ref('int_character_work_styles_centered') }}

GROUP BY character_code

HAVING COUNT(*) <> 21

    OR COUNT(DISTINCT trait_name) <> 21