SELECT *

FROM {{ ref('int_character_work_styles_centered') }}

WHERE ABS(

    character_score
    - (original_score - population_mean)

) > 0.000000001

OR character_score IS NULL