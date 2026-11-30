SELECT DISTINCT
    TRIM(name) AS trait_name

FROM {{ source('bronze', 'raw_onet_traits') }}

WHERE NULLIF(TRIM(name), '') IS NOT NULL