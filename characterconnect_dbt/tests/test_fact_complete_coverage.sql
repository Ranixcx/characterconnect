WITH expected AS (

    SELECT
        characters.character_code,
        postings.source_posting_id,
        postings.onet_code

    FROM {{ ref('stg_characters') }} AS characters

    CROSS JOIN {{ ref('dim_posting_build') }} AS postings

),

actual AS (

    SELECT
        character_code,
        source_posting_id,
        onet_code,
        COUNT(DISTINCT trait_name) AS trait_count

    FROM {{ ref('fact_character_job_match_build') }}

    GROUP BY
        character_code,
        source_posting_id,
        onet_code

)

SELECT
    expected.character_code,
    expected.source_posting_id,
    expected.onet_code,
    COALESCE(actual.trait_count, 0) AS trait_count

FROM expected

LEFT JOIN actual

    ON expected.character_code = actual.character_code

    AND expected.source_posting_id = actual.source_posting_id

    AND expected.onet_code = actual.onet_code

WHERE COALESCE(actual.trait_count, 0) <> 21