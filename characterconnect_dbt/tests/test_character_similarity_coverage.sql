SELECT *

FROM {{ ref('int_character_work_styles') }}

WHERE contributing_traits <> (

    SELECT COUNT(DISTINCT trait_id)

    FROM {{ ref('int_scoring_similarity') }}

)

OR contributing_traits = 0