SELECT
    source_posting_id,
    title,
    description,
    company,
    salary,
    salary_currency,
    city,
    onet_code

FROM {{ ref('int_representative_posting') }}
