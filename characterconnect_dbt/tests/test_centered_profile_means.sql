SELECT
    trait_name,

    AVG(character_score) AS centered_mean

FROM {{ ref('int_character_work_styles_centered') }}

GROUP BY trait_name

HAVING ABS(AVG(character_score)) > 0.000000001