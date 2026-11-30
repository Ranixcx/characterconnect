
WITH source_data AS (

    SELECT
        source_posting_id,
        source_name,
        payload,
        ingested_at

    FROM {{ source('bronze', 'raw_job_postings') }}

),

extracted AS (

    SELECT
        source_name || ':' || source_posting_id
            AS source_posting_id,

        source_name,

        NULLIF(TRIM(payload ->> 'title'), '')
            AS title,

        NULLIF(TRIM(payload ->> 'description_text'), '')
            AS description,

        NULLIF(TRIM(payload ->> 'organization'), '')
            AS company,

        COALESCE(
            payload ->> 'ai_salary_min_value',
            payload #>> '{salary,value,minValue}'
        ) AS salary_min_raw,

        COALESCE(
            payload ->> 'ai_salary_max_value',
            payload #>> '{salary,value,maxValue}'
        ) AS salary_max_raw,

        COALESCE(
            payload ->> 'ai_salary_value',
            payload #>> '{salary,value,value}',
            payload ->> 'salary'
        ) AS salary_value_raw,

        UPPER(NULLIF(TRIM(COALESCE(
            payload ->> 'ai_salary_currency',
            payload #>> '{salary,currency}'
        )), '')) AS salary_currency,

        UPPER(NULLIF(TRIM(COALESCE(
            payload ->> 'ai_salary_unit_text',
            payload #>> '{salary,value,unitText}'
        )), '')) AS salary_unit,

        CASE
            WHEN jsonb_typeof(payload -> 'cities_derived') = 'array'
            THEN (
                SELECT STRING_AGG(value, ', ')
                FROM jsonb_array_elements_text(
                    payload -> 'cities_derived'
                ) AS items(value)
            )
        END AS city,

        CASE
            WHEN jsonb_typeof(payload -> 'countries_derived') = 'array'
            THEN (
                SELECT STRING_AGG(value, ', ')
                FROM jsonb_array_elements_text(
                    payload -> 'countries_derived'
                ) AS items(value)
            )
        END AS country,

        CASE
            WHEN jsonb_typeof(payload -> 'locations_derived') = 'array'
            THEN (
                SELECT STRING_AGG(value, ', ')
                FROM jsonb_array_elements_text(
                    payload -> 'locations_derived'
                ) AS items(value)
            )
        END AS location,

        NULLIF(TRIM(payload ->> 'url'), '')
            AS job_url,

        NULLIF(TRIM(payload ->> 'date_posted'), '')
            AS date_posted,

        NULLIF(TRIM(payload ->> 'date_valid_through'), '')
            AS date_valid_through,

        CASE
            WHEN jsonb_typeof(payload -> 'ai_key_skills') = 'array'
            THEN payload -> 'ai_key_skills'
            ELSE '[]'::jsonb
        END AS skills,

        NULLIF(TRIM(payload ->> 'ai_experience_level'), '')
            AS experience_level,

        NULLIF(TRIM(payload ->> 'ai_work_arrangement'), '')
            AS work_arrangement,

        NULLIF(TRIM(payload ->> 'ai_education'), '')
            AS education,

        NULLIF(TRIM(payload ->> 'ai_requirements_summary'), '')
            AS requirements_summary,

        ingested_at

    FROM source_data

),

typed AS (

    SELECT
        *,

        CASE
            WHEN salary_min_raw ~ '^[0-9]{1,10}(\.[0-9]{1,2})?$'
            THEN salary_min_raw::numeric
        END AS salary_min,

        CASE
            WHEN salary_max_raw ~ '^[0-9]{1,10}(\.[0-9]{1,2})?$'
            THEN salary_max_raw::numeric
        END AS salary_max,

        CASE
            WHEN salary_value_raw ~ '^[0-9]{1,10}(\.[0-9]{1,2})?$'
            THEN salary_value_raw::numeric
        END AS salary_value

    FROM extracted

),

normalized AS (

    SELECT
        *,

        CASE
            WHEN salary_min IS NOT NULL
                AND salary_max IS NOT NULL
                AND salary_min <= salary_max
            THEN (salary_min + salary_max) / 2.0

            WHEN salary_value IS NOT NULL
            THEN salary_value

            ELSE NULL
        END AS salary_midpoint

    FROM typed

)

SELECT
    source_posting_id,
    source_name,
    title,
    description,
    company,

    CASE
        WHEN salary_unit = 'YEAR'
            AND salary_midpoint <= 9999999999.99
        THEN salary_midpoint::numeric(12,2)
        ELSE NULL
    END AS salary,

    salary_currency,
    city,
    ingested_at,

    country,
    location,
    salary_min,
    salary_max,
    salary_value,
    salary_midpoint,
    salary_unit,
    job_url,
    date_posted,
    date_valid_through,
    skills,
    experience_level,
    work_arrangement,
    education,
    requirements_summary

FROM normalized

WHERE title IS NOT NULL
