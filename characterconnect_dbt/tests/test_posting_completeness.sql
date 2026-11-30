SELECT *

FROM {{ ref('int_representative_posting') }}

WHERE completeness_score IS NULL

    OR completeness_score NOT BETWEEN 0 AND 8