SELECT *

FROM {{ ref('stg_job_postings') }}

WHERE salary_min < 0

    OR salary_max < 0

    OR salary_value < 0

    OR salary_min > salary_max