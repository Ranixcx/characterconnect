SELECT *

FROM {{ ref('stg_job_postings') }}

WHERE salary IS NOT NULL

    AND (

        salary_unit IS DISTINCT FROM 'YEAR'

        OR salary_midpoint IS NULL

        OR salary <> ROUND(salary_midpoint, 2)

        OR salary_currency IS NULL

    )