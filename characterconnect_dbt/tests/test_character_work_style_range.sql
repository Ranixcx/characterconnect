SELECT *

FROM {{ ref('int_character_work_styles') }}

WHERE character_score IS NULL

    OR character_score NOT BETWEEN -1 AND 1