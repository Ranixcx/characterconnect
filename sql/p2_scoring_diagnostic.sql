WITH trait_baselines AS (

    SELECT
        trait_name,
        AVG(character_score) AS mean_score

    FROM silver.int_character_work_styles

    GROUP BY trait_name

),

centered_profiles AS (

    SELECT
        w.character_code,
        w.trait_name,

        w.character_score - b.mean_score
            AS centered_score

    FROM silver.int_character_work_styles w

    JOIN trait_baselines b
        ON w.trait_name = b.trait_name

),

occupation_matches AS (

    SELECT
        c.character_code,
        o.onet_code,

        SUM(c.centered_score * o.job_score)
        / NULLIF(SUM(ABS(o.job_score)), 0)
            AS compatibility

    FROM centered_profiles c

    JOIN silver.stg_occupation_scores o
        ON c.trait_name = o.trait_name

    JOIN silver.int_representative_posting p
        ON o.onet_code = p.onet_code

    GROUP BY
        c.character_code,
        o.onet_code

),

ranked_matches AS (

    SELECT
        *,

        ROW_NUMBER() OVER (

            PARTITION BY character_code

            ORDER BY
                compatibility DESC,
                onet_code

        ) AS occupation_rank

    FROM occupation_matches

)

SELECT
    o.title AS occupation,

    COUNT(*) AS top_matches,

    ROUND(
        100.0 * COUNT(*) /
        SUM(COUNT(*)) OVER (),
        2
    ) AS percentage

FROM ranked_matches r

JOIN production.dim_occupation o
    ON r.onet_code = o.onet_code
    AND o.is_current = TRUE

WHERE r.occupation_rank = 1

GROUP BY o.title

ORDER BY top_matches DESC;