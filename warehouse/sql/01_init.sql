-- Separate zones inside your Data Warehouse database
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS production;

-- Dimension: Date
CREATE TABLE production.dim_date (
    date_key    INTEGER PRIMARY KEY,            -- YYYYMMDD, e.g. 20261117
    full_date   DATE NOT NULL UNIQUE,
    year        SMALLINT NOT NULL,
    quarter     SMALLINT NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month       SMALLINT NOT NULL CHECK (month BETWEEN 1 AND 12),
    day         SMALLINT NOT NULL CHECK (day BETWEEN 1 AND 31)
);

-- Dimension: Trait
CREATE TABLE production.dim_trait (
    trait_key   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        TEXT NOT NULL UNIQUE,
    description TEXT,
    category    TEXT NOT NULL CHECK (category IN (
        'Conscientious and Rule Oriented',
        'Emotionally Resilient',
        'Interpersonally Oriented',
        'Proactive and Growth Oriented'
    ))
);

-- Dimension: Character
CREATE TABLE production.dim_character (
    character_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_code   TEXT NOT NULL UNIQUE,         -- natural key, e.g. GOT/1
    name          TEXT NOT NULL,
    movie_title   TEXT,                         -- movie / series it comes from
    description   TEXT
);

-- Dimension: Job Posting (SCD Type 2)
CREATE TABLE production.dim_posting (
    posting_key       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_posting_id TEXT NOT NULL,            -- natural key, repeats across versions
    title             TEXT NOT NULL,
    description       TEXT,
    company           TEXT,
    salary            NUMERIC(12, 2),           -- supports full annual salaries
    salary_currency   TEXT DEFAULT 'USD',
    city              TEXT,                     -- fixed: PostgreSQL uses TEXT, not string
    valid_from        DATE NOT NULL,
    valid_to          DATE,
    is_current        BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (source_posting_id, valid_from),
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

-- Guarantees at most one active version per posting
CREATE UNIQUE INDEX uq_dim_posting_current
    ON production.dim_posting (source_posting_id)
    WHERE is_current = TRUE;

-- Dimension: Occupation (SCD Type 2)
CREATE TABLE production.dim_occupation (
    occupation_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    onet_code      TEXT NOT NULL,
    title          TEXT NOT NULL,
    description    TEXT,
    valid_from     DATE NOT NULL,
    valid_to       DATE,
    is_current     BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (onet_code, valid_from),
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

-- Guarantees at most one active version per O*NET code
CREATE UNIQUE INDEX uq_dim_occupation_current
    ON production.dim_occupation (onet_code)
    WHERE is_current = TRUE;

-- Fact: Character-Job Match (per trait)
-- Note: change NUMERIC(5, 4) -> NUMERIC(5, 2) if your scores are 0..100 instead of 0..1
CREATE TABLE production.fact_character_job_match (
    match_fact_id   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    character_key   INTEGER NOT NULL REFERENCES production.dim_character(character_key),
    date_key        INTEGER NOT NULL REFERENCES production.dim_date(date_key),
    posting_key     INTEGER NOT NULL REFERENCES production.dim_posting(posting_key),
    occupation_key  INTEGER NOT NULL REFERENCES production.dim_occupation(occupation_key),
    trait_key       INTEGER NOT NULL REFERENCES production.dim_trait(trait_key),
    character_score NUMERIC(5, 4) NOT NULL,     -- non-additive (e.g. 0.0000 to 1.0000)
    job_score       NUMERIC(5, 4) NOT NULL,     -- non-additive
    match_score     NUMERIC(5, 4) NOT NULL,     -- non-additive
    -- Prevents duplicate rows if an Airflow task is re-run
    UNIQUE (character_key, date_key, posting_key, occupation_key, trait_key)
);

-- Indexes on foreign keys for faster star-schema joins
CREATE INDEX idx_fact_match_character  ON production.fact_character_job_match (character_key);
CREATE INDEX idx_fact_match_date       ON production.fact_character_job_match (date_key);
CREATE INDEX idx_fact_match_posting    ON production.fact_character_job_match (posting_key);
CREATE INDEX idx_fact_match_occupation ON production.fact_character_job_match (occupation_key);
CREATE INDEX idx_fact_match_trait      ON production.fact_character_job_match (trait_key);