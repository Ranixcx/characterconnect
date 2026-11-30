SELECT
    trait_id,
    TRIM(trait_low) AS trait_low,
    TRIM(trait_high) AS trait_high

FROM {{ source('bronze', 'raw_traits') }}

WHERE trait_id BETWEEN 1 AND 525
  AND NULLIF(TRIM(trait_low), '') IS NOT NULL
  AND NULLIF(TRIM(trait_high), '') IS NOT NULL