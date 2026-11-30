SELECT
    onet_code,
    COUNT(*) AS number_of_postings

FROM {{ ref('int_representative_posting') }}

GROUP BY onet_code

HAVING COUNT(*) > 1