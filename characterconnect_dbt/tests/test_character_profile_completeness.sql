SELECT
    characters.character_code,
    COUNT(profiles.trait_name) AS number_of_traits

FROM {{ ref('stg_characters') }} AS characters

LEFT JOIN {{ ref('int_character_work_styles') }} AS profiles

    ON characters.character_code = profiles.character_code

GROUP BY characters.character_code

HAVING COUNT(profiles.trait_name) <> 21