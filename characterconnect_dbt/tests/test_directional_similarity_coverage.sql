WITH expected_pairs AS (

    SELECT
        traits.trait_id,
        styles.trait_name

    FROM {{ ref('stg_traits') }} AS traits

    CROSS JOIN {{ ref('stg_onet_traits') }} AS styles

)

SELECT
    expected.trait_id,
    expected.trait_name

FROM expected_pairs AS expected

LEFT JOIN {{ ref('stg_directional_similarity') }} AS actual

    ON expected.trait_id = actual.trait_id

    AND expected.trait_name = actual.trait_name

WHERE actual.trait_id IS NULL