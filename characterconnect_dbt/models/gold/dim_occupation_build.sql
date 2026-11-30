SELECT
    onet_code,
    title,
    CAST(NULL AS TEXT) AS description

FROM {{ ref('stg_occupations') }}