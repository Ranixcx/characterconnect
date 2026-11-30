{{ config(materialized='table') }}

WITH character_scores AS (

    SELECT
        character_code,
        trait_id,
        normalized_score

    FROM {{ ref('stg_character_scores') }}

),

similarity AS (

    SELECT
        trait_id,
        trait_name,
        similarity_score

    FROM {{ ref('int_scoring_similarity') }}

),

combined AS (

    SELECT
        characters.character_code,
        similarity.trait_name,
        characters.trait_id,

        characters.normalized_score
            * similarity.similarity_score
            AS weighted_score

    FROM character_scores AS characters

    INNER JOIN similarity

        ON characters.trait_id = similarity.trait_id

)

SELECT
    character_code,
    trait_name,

    AVG(weighted_score) AS character_score,

    COUNT(*) AS contributing_traits

FROM combined

GROUP BY
    character_code,
    trait_name