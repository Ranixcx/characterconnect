
{% macro publish_dimensions() %}

    {% set publish_sql %}

        BEGIN;

        -- 1. CHARACTER DIMENSION (SCD TYPE 1)

        INSERT INTO production.dim_character AS existing (
            source_code,
            name,
            movie_title,
            description
        )

        SELECT
            source_code,
            name,
            movie_title,
            description

        FROM {{ ref('dim_character_build') }}

        ON CONFLICT (source_code)

        DO UPDATE SET
            name = EXCLUDED.name,
            movie_title = EXCLUDED.movie_title,
            description = COALESCE(
                EXCLUDED.description,
                existing.description
            )

        WHERE
            existing.name IS DISTINCT FROM EXCLUDED.name
            OR existing.movie_title IS DISTINCT FROM EXCLUDED.movie_title
            OR (
                EXCLUDED.description IS NOT NULL
                AND existing.description IS DISTINCT FROM EXCLUDED.description
            );


        -- 2. DATE DIMENSION

        INSERT INTO production.dim_date (
            date_key,
            full_date,
            year,
            quarter,
            month,
            day
        )

        SELECT
            date_key,
            full_date,
            year,
            quarter,
            month,
            day

        FROM {{ ref('dim_date_build') }}

        ON CONFLICT (date_key) DO NOTHING;


        -- 3. OCCUPATION DIMENSION (SCD TYPE 2)

        -- Close previous versions when information changes.

        UPDATE production.dim_occupation AS target

        SET
            valid_to = CURRENT_DATE,
            is_current = FALSE

        FROM {{ ref('dim_occupation_build') }} AS source

        WHERE target.onet_code = source.onet_code
          AND target.is_current = TRUE
          AND target.valid_from < CURRENT_DATE
          AND (
              target.title IS DISTINCT FROM source.title
              OR (
                  source.description IS NOT NULL
                  AND target.description IS DISTINCT FROM source.description
              )
          );


        -- Update changes occurring on the same day.

        UPDATE production.dim_occupation AS target

        SET
            title = source.title,
            description = COALESCE(
                source.description,
                target.description
            )

        FROM {{ ref('dim_occupation_build') }} AS source

        WHERE target.onet_code = source.onet_code
          AND target.is_current = TRUE
          AND target.valid_from = CURRENT_DATE
          AND (
              target.title IS DISTINCT FROM source.title
              OR (
                  source.description IS NOT NULL
                  AND target.description IS DISTINCT FROM source.description
              )
          );


        -- Insert new occupations and new historical versions.

        INSERT INTO production.dim_occupation (
            onet_code,
            title,
            description,
            valid_from,
            valid_to,
            is_current
        )

        SELECT
            source.onet_code,
            source.title,
            source.description,
            CURRENT_DATE,
            NULL,
            TRUE

        FROM {{ ref('dim_occupation_build') }} AS source

        WHERE NOT EXISTS (

            SELECT 1

            FROM production.dim_occupation AS target

            WHERE target.onet_code = source.onet_code
              AND target.is_current = TRUE

        );

        COMMIT;
    -- 4. TRAIT DIMENSION (SCD TYPE 1)

INSERT INTO production.dim_trait AS existing (
    name,
    description,
    category
)

SELECT
    name,
    description,
    category

FROM {{ ref('dim_trait_build') }}

ON CONFLICT (name)

DO UPDATE SET
    description = EXCLUDED.description,
    category = EXCLUDED.category

WHERE
    existing.description IS DISTINCT FROM EXCLUDED.description
    OR existing.category IS DISTINCT FROM EXCLUDED.category;
    
    {% endset %}

    {% do run_query(publish_sql) %}

    {{ log("Production dimensions published successfully.", info=True) }}

{% endmacro %}
