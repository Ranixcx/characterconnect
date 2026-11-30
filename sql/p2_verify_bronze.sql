SELECT 'raw_characters' AS table_name,
       COUNT(*) AS row_count
FROM bronze.raw_characters

UNION ALL

SELECT 'raw_traits', COUNT(*)
FROM bronze.raw_traits

UNION ALL

SELECT 'raw_character_scores', COUNT(*)
FROM bronze.raw_character_scores

UNION ALL

SELECT 'raw_occupations', COUNT(*)
FROM bronze.raw_occupations

UNION ALL

SELECT 'raw_onet_traits', COUNT(*)
FROM bronze.raw_onet_traits

UNION ALL

SELECT 'raw_occupation_scores', COUNT(*)
FROM bronze.raw_occupation_scores

UNION ALL

SELECT 'raw_similarity', COUNT(*)
FROM bronze.raw_similarity

UNION ALL

SELECT 'raw_job_postings', COUNT(*)
FROM bronze.raw_job_postings;