SELECT
    trait_id,
    trait_low,
    trait_high,
    trait_name,
    similarity_score,
    method

FROM {{ ref('stg_directional_similarity') }}

WHERE trait_id NOT BETWEEN 235 AND 266

    AND trait_id NOT BETWEEN 333 AND 335

    AND trait_id NOT IN (
        4, 20, 48, 61, 63, 69, 70,
        80, 83, 97, 108, 116, 138,
        145, 148, 175, 176, 190,
        202, 209, 210, 216, 220,
        226, 227, 270, 271, 272,
        273, 274, 276, 277, 284,
        321, 332, 369, 376, 387,
        412, 421, 429, 473, 481,
        511, 512, 515
    )