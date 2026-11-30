WITH calendar AS (

    SELECT
        generate_series(
            DATE '{{ var("calendar_start", "2026-01-01") }}',
            DATE '{{ var("calendar_end", "2030-12-31") }}',
            INTERVAL '1 day'
        )::DATE AS full_date

)

SELECT
    TO_CHAR(full_date, 'YYYYMMDD')::INTEGER AS date_key,
    full_date,
    EXTRACT(YEAR FROM full_date)::INTEGER AS year,
    EXTRACT(QUARTER FROM full_date)::INTEGER AS quarter,
    EXTRACT(MONTH FROM full_date)::INTEGER AS month,
    EXTRACT(DAY FROM full_date)::INTEGER AS day

FROM calendar