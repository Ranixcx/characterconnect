SELECT
    character_code AS source_code,
    name,
    movie_title,
    CAST(NULL AS TEXT) AS description

FROM {{ ref('stg_characters') }}