SELECT
    trait_id,
    TRIM(trait_low) AS trait_low,
    TRIM(trait_high) AS trait_high,
    TRIM(onet_trait) AS trait_name,
    similarity_score,
    method

FROM {{ source('bronze', 'raw_directional_similarity') }}

WHERE similarity_score BETWEEN -1 AND 1

    AND trait_id BETWEEN 1 AND 525

    AND method = 'WORD2VEC_DIRECTIONAL'