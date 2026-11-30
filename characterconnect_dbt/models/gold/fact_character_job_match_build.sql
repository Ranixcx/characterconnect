{{ config(materialized='table') }}

WITH character_profiles AS (

    SELECT
        character_code,
        trait_name,
        character_score

    FROM {{ ref('int_character_work_styles_centered') }}

),

occupation_profiles AS (

    SELECT
        onet_code,
        trait_name,
        job_score,

        SUM(ABS(job_score)) OVER (
            PARTITION BY onet_code
        ) AS total_absolute_importance

    FROM {{ ref('stg_occupation_scores') }}

),

representative_postings AS (

    SELECT
        source_posting_id,
        onet_code

    FROM {{ ref('dim_posting_build') }}

)

SELECT
    characters.character_code,
    postings.source_posting_id,
    occupations.onet_code,
    characters.trait_name,

    characters.character_score,

    occupations.job_score,

    (
        characters.character_score
        * occupations.job_score
    ) / NULLIF(
        occupations.total_absolute_importance,
        0
    ) AS match_score

FROM representative_postings AS postings

INNER JOIN occupation_profiles AS occupations

    ON postings.onet_code = occupations.onet_code

INNER JOIN character_profiles AS characters

    ON occupations.trait_name = characters.trait_name