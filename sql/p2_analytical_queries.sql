-- Q1: Best occupations for Prince Hamlet

SELECT
    character_name,
    occupation_title,
    posting_title,
    company,
    ROUND(compatibility_score, 6) AS compatibility

FROM production.v_latest_matches

WHERE character_code = 'HML/1'

ORDER BY compatibility_score DESC

LIMIT 10;

-- Q2: Best characters for Data Scientists

SELECT
    character_name,
    movie_title,
    occupation_title,
    ROUND(compatibility_score, 6) AS compatibility

FROM production.v_latest_matches

WHERE onet_code = '15-2051.00'

ORDER BY compatibility_score DESC

LIMIT 10;

-- Q3: Occupations most frequently ranked first

WITH ranked_matches AS (

    SELECT
        character_key,
        onet_code,
        occupation_title,
        compatibility_score,

        ROW_NUMBER() OVER (

            PARTITION BY character_key

            ORDER BY
                compatibility_score DESC,
                onet_code

        ) AS occupation_rank

    FROM production.v_latest_matches

)

SELECT
    occupation_title,

    COUNT(*) AS number_of_characters,

    ROUND(
        100.0 * COUNT(*) /
        SUM(COUNT(*)) OVER (),
        2
    ) AS percentage

FROM ranked_matches

WHERE occupation_rank = 1

GROUP BY occupation_title

ORDER BY number_of_characters DESC;

-- Q4: Negative contributions for Hamlet
-- and the Data Scientist occupation

SELECT
    c.name AS character_name,
    o.title AS occupation_title,
    t.name AS work_style,
    t.category,

    ROUND(f.character_score, 6)
        AS character_score,

    ROUND(f.job_score, 6)
        AS job_score,

    ROUND(f.match_score, 6)
        AS negative_contribution

FROM production.fact_character_job_match f

JOIN production.dim_character c
    ON f.character_key = c.character_key

JOIN production.dim_occupation o
    ON f.occupation_key = o.occupation_key

JOIN production.dim_trait t
    ON f.trait_key = t.trait_key

JOIN production.dim_date d
    ON f.date_key = d.date_key

WHERE c.source_code = 'HML/1'

    AND o.onet_code = '15-2051.00'

    AND f.match_score < 0

    AND d.full_date = (

        SELECT MAX(snapshot_date)
        FROM production.v_latest_matches

    )

ORDER BY f.match_score ASC;

-- Q5: Best fictional universes for Data Scientists

SELECT
    movie_title,

    COUNT(DISTINCT character_key)
        AS number_of_characters,

    ROUND(AVG(compatibility_score), 6)
        AS average_compatibility,

    ROUND(MAX(compatibility_score), 6)
        AS best_compatibility

FROM production.v_latest_matches

WHERE onet_code = '15-2051.00'

    AND movie_title IS NOT NULL

GROUP BY movie_title

HAVING COUNT(DISTINCT character_key) >= 3

ORDER BY AVG(compatibility_score) DESC

LIMIT 10;

-- Q6: Closest character to an example user profile

WITH user_profile AS (

    SELECT *

    FROM (

        VALUES
            ('Innovation', 0.06),
            ('Empathy', 0.03),
            ('Leadership Orientation', 0.05),
            ('Attention to Detail', 0.04),
            ('Stress Tolerance', 0.05)

    ) AS profile(trait_name, user_score)

)

SELECT
    c.name AS character_name,
    c.movie_title,

    ROUND(

        SQRT(

            AVG(

                POWER(
                    w.character_score
                    - u.user_score,
                    2
                )

            )

        )::numeric,

        6

    ) AS personality_distance

FROM silver.int_character_work_styles w

JOIN user_profile u
    ON w.trait_name = u.trait_name

JOIN production.dim_character c
    ON w.character_code = c.source_code

GROUP BY
    c.character_key,
    c.name,
    c.movie_title

HAVING COUNT(*) = (

    SELECT COUNT(*)
    FROM user_profile

)

ORDER BY personality_distance ASC

LIMIT 10;

-- Q7: Summary of best occupation matches

WITH ranked_matches AS (

    SELECT
        character_key,
        onet_code,
        compatibility_score,

        ROW_NUMBER() OVER (

            PARTITION BY character_key

            ORDER BY
                compatibility_score DESC,
                onet_code

        ) AS occupation_rank

    FROM production.v_latest_matches

)

SELECT
    COUNT(*) AS total_characters,

    ROUND(AVG(compatibility_score), 6)
        AS average_best_compatibility,

    ROUND(MIN(compatibility_score), 6)
        AS lowest_best_compatibility,

    ROUND(MAX(compatibility_score), 6)
        AS highest_best_compatibility,

    COUNT(DISTINCT onet_code)
        AS distinct_top_occupations

FROM ranked_matches

WHERE occupation_rank = 1;

-- Q8: Best real job advertisements for Hamlet

SELECT
    character_name,
    occupation_title,
    posting_title,
    company,
    city,
    salary,
    salary_currency,

    ROUND(compatibility_score, 6)
        AS compatibility

FROM production.v_latest_matches

WHERE character_code = 'HML/1'

ORDER BY compatibility_score DESC

LIMIT 10;
