SELECT
    styles.trait_name AS name,
    categories.description,
    categories.category

FROM {{ ref('stg_onet_traits') }} AS styles

LEFT JOIN {{ ref('onet_trait_categories') }} AS categories

    ON styles.trait_name = categories.trait_name