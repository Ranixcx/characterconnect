INSERT INTO bronze.raw_job_postings (
    source_posting_id,
    source_name,
    payload
)
VALUES
(
    'TEST001',
    'synthetic_test',
    '{
        "id": "TEST001",
        "title": "Senior Data Engineer",
        "description_text": "Synthetic test: Build ETL pipelines.",
        "organization": "Test Company A",
        "salary": 75000,
        "ai_salary_currency": "USD",
        "locations": ["New York"]
    }'::jsonb
),
(
    'TEST002',
    'synthetic_test',
    '{
        "id": "TEST002",
        "title": "Junior Data Engineer",
        "description_text": "Synthetic test: Maintain data pipelines.",
        "organization": "Test Company B",
        "locations": ["Boston"]
    }'::jsonb
),
(
    'TEST003',
    'synthetic_test',
    '{
        "id": "TEST003",
        "title": "ETL Developer",
        "organization": "Test Company C"
    }'::jsonb
),
(
    'TEST004',
    'synthetic_test',
    '{
        "id": "TEST004",
        "title": "Software Engineer",
        "description_text": "Synthetic test: Develop applications.",
        "organization": "Test Company D",
        "salary": 85000,
        "ai_salary_currency": "USD",
        "locations": ["London"]
    }'::jsonb
),
(
    'TEST005',
    'synthetic_test',
    '{
        "id": "TEST005",
        "title": "Data Scientists",
        "description_text": "Synthetic test: Develop statistical models.",
        "organization": "Test Company E",
        "salary": 90000,
        "ai_salary_currency": "USD",
        "locations": ["Chicago"]
    }'::jsonb
),
(
    'TEST006',
    'synthetic_test',
    '{
        "id": "TEST006",
        "title": "Unknown Specialist",
        "organization": "Test Company F"
    }'::jsonb
)
ON CONFLICT (source_name, source_posting_id)
DO NOTHING;