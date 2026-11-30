CREATE TABLE IF NOT EXISTS bronze.raw_directional_similarity (

    trait_id INTEGER NOT NULL,

    trait_low TEXT NOT NULL,

    trait_high TEXT NOT NULL,

    onet_trait TEXT NOT NULL,

    similarity_score DOUBLE PRECISION NOT NULL,

    method TEXT NOT NULL DEFAULT 'WORD2VEC_DIRECTIONAL',

    PRIMARY KEY (trait_id, onet_trait),

    CHECK (trait_id BETWEEN 1 AND 525),

    CHECK (similarity_score BETWEEN -1 AND 1)

);