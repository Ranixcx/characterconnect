CREATE OR REPLACE VIEW production.v_character_job_matches AS

SELECT
    d.full_date AS snapshot_date,

    c.character_key,
    c.source_code AS character_code,
    c.name AS character_name,
    c.movie_title,

    o.occupation_key,
    o.onet_code,
    o.title AS occupation_title,

    p.posting_key,
    p.source_posting_id,
    p.title AS posting_title,
    p.company,
    p.salary,
    p.salary_currency,
    p.city,

    SUM(f.match_score) AS compatibility_score,

    COUNT(*) AS contributing_work_styles

FROM production.fact_character_job_match f

JOIN production.dim_character c
    ON f.character_key = c.character_key

JOIN production.dim_occupation o
    ON f.occupation_key = o.occupation_key

JOIN production.dim_posting p
    ON f.posting_key = p.posting_key

JOIN production.dim_date d
    ON f.date_key = d.date_key

GROUP BY
    d.full_date,
    c.character_key,
    c.source_code,
    c.name,
    c.movie_title,
    o.occupation_key,
    o.onet_code,
    o.title,
    p.posting_key,
    p.source_posting_id,
    p.title,
    p.company,
    p.salary,
    p.salary_currency,
    p.city;


CREATE OR REPLACE VIEW production.v_latest_matches AS

SELECT *

FROM production.v_character_job_matches

WHERE snapshot_date = (

    SELECT MAX(d.full_date)

    FROM production.fact_character_job_match f

    JOIN production.dim_date d
        ON f.date_key = d.date_key

);