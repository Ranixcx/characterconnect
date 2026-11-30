
-- CharacterConnect - Assignment 2
-- Bronze layer: source data and ingestion tables

CREATE SCHEMA IF NOT EXISTS bronze;

-- 1. Original fictional character information
CREATE TABLE IF NOT EXISTS bronze.raw_characters (
    character_code TEXT PRIMARY KEY,
    name TEXT,
    work_code TEXT,
    work_name TEXT
);

-- 2. Original 525 personality trait pairs
CREATE TABLE IF NOT EXISTS bronze.raw_traits (
    trait_id INTEGER PRIMARY KEY,
    trait_low TEXT,
    trait_high TEXT
);

-- 3. Character personality scores
CREATE TABLE IF NOT EXISTS bronze.raw_character_scores (
    character_code TEXT NOT NULL,
    trait_id INTEGER NOT NULL,
    score NUMERIC,
    PRIMARY KEY (character_code, trait_id)
);

-- 4. O*NET occupations
CREATE TABLE IF NOT EXISTS bronze.raw_occupations (
    onet_code TEXT PRIMARY KEY,
    title TEXT
);

-- 5. O*NET work styles
CREATE TABLE IF NOT EXISTS bronze.raw_onet_traits (
    name TEXT PRIMARY KEY
);

-- 6. Occupation work style importance
CREATE TABLE IF NOT EXISTS bronze.raw_occupation_scores (
    onet_code TEXT NOT NULL,
    trait_name TEXT NOT NULL,
    importance NUMERIC,
    PRIMARY KEY (onet_code, trait_name)
);

-- 7. Similarities between character and O*NET traits
CREATE TABLE IF NOT EXISTS bronze.raw_similarity (
    onet_trait TEXT NOT NULL,
    trait_id INTEGER NOT NULL,
    sim_to_high NUMERIC,
    sim_to_low NUMERIC,
    method TEXT,
    PRIMARY KEY (onet_trait, trait_id)
);

-- 8. Raw job postings retrieved through the API
CREATE TABLE IF NOT EXISTS bronze.raw_job_postings (
    source_posting_id TEXT NOT NULL,
    source_name TEXT NOT NULL,
    payload JSONB NOT NULL,
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (source_name, source_posting_id)
);
