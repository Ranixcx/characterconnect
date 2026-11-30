SELECT COUNT(*) AS number_of_postings

FROM {{ ref('stg_job_postings') }}

WHERE source_name = 'linkedin_rapidapi'

HAVING COUNT(*) = 0