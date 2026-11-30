{{ config(materialized='table') }}

WITH original_profiles AS (

    SELECT
        character_code,
        trait_name,
        character_score,
        contributing_traits

    FROM {{ ref('int_character_work_styles') }}

),

trait_baselines AS (

    SELECT
        trait_name,

        AVG(character_score) AS population_mean

    FROM original_profiles

    GROUP BY trait_name

)

SELECT
    profiles.character_code,
    profiles.trait_name,

    profiles.character_score AS original_score,

    baselines.population_mean,

    profiles.character_score
        - baselines.population_mean
        AS character_score,

    profiles.contributing_traits

FROM original_profiles AS profiles

INNER JOIN trait_baselines AS baselines

    ON profiles.trait_name = baselines.trait_name