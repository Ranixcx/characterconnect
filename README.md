# CharacterConnect — Assignment 2

MINDS — Data Engineering | INSA Lyon

**Team:** Rania Chaari, Raphael Wintersdorff, Joudy Suleiman

## Overview

CharacterConnect is an exploratory career recommendation data warehouse linking fictional character personality profiles, O*NET occupational work styles and real job advertisements. A Streamlit interface allows users to select personality levels and skills, explore occupations and discover similar fictional characters. It is not a validated employment screening or psychological assessment tool.

## Changes from Assignment 1

- Replaced the original constellation with one fact table and five dimensions.
- Added dynamic job advertisements through the LinkedIn job search API on RapidAPI.
- Automated ingestion, transformation, testing and publication with Apache Airflow and dbt.
- Replaced placeholder similarities with a precomputed Word2Vec-based matrix.
- Added mean-centered character profiles, occupation mapping and representative advertisement selection.
- Added daily fact snapshots and an interactive Streamlit application.

## Architecture

```mermaid
flowchart TD
  A[SWCPQ character data] --> D[Airflow and Python ingestion]
  B[O*NET work styles] --> D
  C[LinkedIn job API] --> D
  S[Precomputed semantic similarities] --> D
  D --> E[PostgreSQL Bronze]
  E --> F[dbt Silver transformations]
  F --> G[dbt Gold build models]
  G --> H[Transactional publication macros]
  H --> I[Production star schema]
  I --> J[SQL analytical views]
  J --> K[Streamlit]
  F --> K
```

Bronze stores parsed source records and raw JSON advertisements. Silver cleans and maps data, selects one representative posting per mapped occupation, and computes character profiles. Gold build models prepare dimensions and fact records; publication macros preserve the constraints of the production tables.

## Data sources

| Source | Content | Observed coverage |
|---|---|---:|
| SWCPQ | Fictional character personality scores | 2,125 characters, 525 scales |
| O*NET | Occupational Work Styles Impact values | 891 occupations, 21 work styles |
| LinkedIn via RapidAPI | Job advertisements | 77 unique advertisements in the demonstration snapshot |
| Team-derived Word2Vec matrix | Semantic coefficients | 11,025 trait/work-style pairs |

See [data/README.md](data/README.md) for input files and attribution. Raw source datasets and credentials are excluded from Git. Obtain the exact team similarity matrix separately if redistribution has not been authorized.

## Repository structure

```text
app/                       Streamlit application and Dockerfile
characterconnect_dbt/      Sources, models, seeds, tests and macros
orchestration/             Airflow DAG and Docker configuration
warehouse/                 PostgreSQL Compose and initialization SQL
scripts/                   Data preparation, ingestion and validation
sql/                       Analytical queries and diagnostics
data/                      Dataset instructions and authorized derived data
docs/                      Results, screenshots and Assignment 1 documentation
Dockerfile.dbt             dbt runtime image
```

## Prerequisites

Docker Desktop with Docker Compose, Git, PowerShell (commands below), Python 3.12 for local preparation if needed, and a valid RapidAPI subscription for live ingestion. The tested development environment used PostgreSQL 18, Airflow 3.3.2, dbt-core 1.12.7 and dbt-postgres 1.11.0. The portable fresh-install configuration has not yet been independently tested.

## Setup on a fresh machine

Run from the repository root. Do not start a second warehouse with the same container/network names if an existing CharacterConnect warehouse is running.

```powershell
 git clone -b project2-integration https://github.com/Ranixcx/characterconnect.git
 cd characterconnect
 Copy-Item warehouse/.env.example warehouse/.env
 Copy-Item characterconnect_dbt/profiles.example.yml characterconnect_dbt/profiles.yml
 code warehouse/.env
```

Set your own database password and RapidAPI key in `warehouse/.env`. Never commit this file. Keep the environment variable names unchanged.

Place the exact source files in `data/raw/` as described in the dataset README. If the authorized matrix is included in `data/derived/`, copy it as follows; otherwise obtain it from the team.

```powershell
New-Item -ItemType Directory -Force data/raw/similarity
Copy-Item data/derived/trait_scores_df.csv data/raw/similarity/trait_scores_df.csv
```

Prepare the six static CSV files using the original preparation script (install its dependencies if necessary):

```powershell
python scripts/prepare_csv.py data/raw
```

Do not use the random placeholder similarity option. The ingestion scripts validate the expected dataset version and row counts.

Start PostgreSQL and build the runtime images:

```powershell
docker compose -f warehouse/docker-compose.yml up -d
docker build -f Dockerfile.dbt -t characterconnect-dbt:1.0 .
docker build -f orchestration/Dockerfile.airflow -t characterconnect-airflow:1.0 orchestration
docker build -t characterconnect-app:1.0 app
```

The numbered warehouse SQL scripts initialize an empty database. They do not automatically rerun on an existing volume.

### Airflow orchestration

Obtain the official Docker Compose configuration for Airflow 3.3.2 using the [Airflow Docker Compose guide](https://airflow.apache.org/docs/apache-airflow/stable/howto/docker-compose/index.html). Save it as `docker-compose.yaml` in a separate Airflow directory. Follow the official initialization instructions for that directory, including its own environment configuration and airflow-init service.

From the CharacterConnect root, set the path to your Airflow Compose file:

```powershell
$env:CHARACTERCONNECT_ROOT = (Get-Location).Path.Replace('\','/')
$AirflowCompose = 'C:/path/to/airflow/docker-compose.yaml'
docker compose -p airflow -f $AirflowCompose -f orchestration/docker-compose.portable.yml up -d
```

Open http://localhost:8080 and trigger `characterconnect_pipeline`. On the first run, enable `refresh_jobs` to populate job advertisements. Subsequent runs can reuse existing Bronze advertisements by setting it to false. The DAG exposes parameters for static input directory, similarity file, job titles, location and request limit. The daily schedule can consume API quota; pause the DAG when not needed.

The DAG runs static ingestion and similarity ingestion with Bronze validation, alongside job ingestion. It then executes dbt seed, run, test, publish_dimensions, publish_postings and publish_facts. The final task refreshes the production fact snapshot. A failed upstream task prevents downstream publication.

### Manual dbt commands

From the repository root:

```powershell
function Invoke-CCDbt {
    docker run --rm `
      --network modeling_default `
      --env-file "$PWD/warehouse/.env" `
      -v "${PWD}:/workspace" `
      -w /workspace/characterconnect_dbt `
      characterconnect-dbt:1.0 @args --profiles-dir .
}
Invoke-CCDbt debug
Invoke-CCDbt test
Invoke-CCDbt docs generate
```

Run the Airflow pipeline before testing populated models. To serve the lineage documentation:

```powershell
docker run --rm --network modeling_default `
  --env-file "$PWD/warehouse/.env" `
  -v "${PWD}:/workspace" -w /workspace/characterconnect_dbt `
  -p 127.0.0.1:8081:8081 characterconnect-dbt:1.0 `
  docs serve --profiles-dir . --host 0.0.0.0 --port 8081 --no-browser
```

Open http://localhost:8081.

### Streamlit

```powershell
docker run -d --name characterconnect-app `
  --network modeling_default --env-file "$PWD/warehouse/.env" `
  -e POSTGRES_HOST=character_job_postgres -e POSTGRES_PORT=5432 `
  -p 127.0.0.1:8501:8501 characterconnect-app:1.0
```

Open http://localhost:8501. The application reads warehouse data without calling the external API. It supports personalized matching, character exploration and occupation exploration.

## Production dimensional model

| Table | Role |
|---|---|
| dim_character | Character identifier, name and fictional work |
| dim_trait | O*NET work style and category |
| dim_occupation | O*NET occupation and version history |
| dim_posting | Representative advertisement and version history |
| dim_date | Calendar date |
| fact_character_job_match | Character score, job score and weighted contribution |

Fact grain: one character × date × posting × occupation × work style. The five dimension keys form a unique combination. Foreign keys and uniqueness constraints are preserved during publication.

## Scoring methodology

The precomputed semantic matrix links 525 bipolar personality scales to 21 O*NET work styles. The current scoring subset excludes 81 scales under a provisional relevance and sensitivity policy, leaving 444. For each character and work style, the original score is the average of normalized character responses multiplied by directional similarity coefficients. The population mean for each work style is then subtracted. The original profiles remain available for comparison.

For centered character score C and signed occupational work-style impact O, each fact contribution is C × O / sum(abs(O)), with the denominator calculated across the occupation's work styles. Summing contributions yields the compatibility score. These values are relative alignment measures, not probabilities.

User dropdown levels are calibrated using the observed standard deviation of each centered work style. Character similarity uses root mean squared distance over answered styles. Advertised skill overlap is reported separately from personality alignment.

## Data quality and incremental behavior

- Static and similarity ingestion validate counts, keys, ranges and coverage.
- Job advertisements are upserted using source identifiers, retaining raw JSON.
- dbt tests cover nulls, relationships, uniqueness, salary consistency, representative posting uniqueness, centered profile properties and fact completeness.
- Same-day publication updates existing fact keys and removes obsolete current-day combinations; older daily snapshots are retained.
- Occupation and posting publication implement daily version history, consolidating same-day changes. Cross-day version changes still require dedicated verification.
- Silver and Gold build models are rebuilt; the project does not claim that every dbt transformation is incremental.

## Analytical results

Observed demonstration snapshot (30 November 2026): 2,125 characters, 891 occupation dimension records, 21 work styles, 77 unique advertisements, 71 mapped advertisements, 10 representative occupations and 446,250 fact rows. The latest analytical view contains 21,250 character–occupation pairs.

Before mean centering, Data Scientists ranked first for all 2,125 characters. After centering, all ten available occupations appeared as a first-ranked occupation, including Data Entry Keyers (956), Software Developers (548), Clinical Data Managers (303) and Data Scientists (82). This demonstrates increased ranking diversity, not validated predictive accuracy.

Run the analytical queries:

```powershell
docker cp sql/p2_analytical_queries.sql character_job_postgres:/tmp/p2_analytical_queries.sql
docker exec character_job_postgres psql -v ON_ERROR_STOP=1 -P pager=off -U de_user -d character_job_dw -f /tmp/p2_analytical_queries.sql
```

The queries cover top occupations per character, top characters per occupation, recommendation distribution, negative trait contributions, fictional universes, example user similarity, aggregate fit statistics and real advertisements. The example user similarity query uses original-scale profiles; the Streamlit interface uses centered profiles.

Results are stored in `docs/results/`. Screenshots should be saved in `docs/screenshots/`.

## Limitations

The demonstration covers only ten representative occupations. Title mapping uses exact matches and curated regex rules; coverage is not equivalent to mapping accuracy. Advertisements may expire and are not guaranteed to remain active. Live API results vary across runs. Trait exclusion, semantic projection, mean centering and user calibration are exploratory design choices without ground-truth employment validation. The precomputed matrix is required for reproduction; regenerating it from embeddings is not yet packaged as a portable workflow. Fresh-install portability and cross-day history need further testing.

## Team contributions

- Raphael Wintersdorff: source data exploration, job API prototype and semantic similarity matrix.
- Joudy Suleiman: dimensional modeling and PostgreSQL warehouse initialization.
- Rania Chaari: SQL integration, ingestion integration, dbt transformations and tests, Airflow integration, analytical queries and Streamlit integration.

Confirm these descriptions and contribution percentages with the team before final submission. Generative AI assistance was used during implementation and documentation; include the actual conversation links and disclosure in the final report.

## References

- SWCPQ: https://openpsychometrics.org/tests/characters/data/
- O*NET: https://www.onetcenter.org/database.html
- RapidAPI: https://rapidapi.com/
- Google News Word2Vec model distribution: https://www.kaggle.com/datasets/leadbest/googlenewsvectorsnegative300
- Apache Airflow: https://airflow.apache.org/
- dbt: https://docs.getdbt.com/
- Streamlit: https://streamlit.io/

See the original project documentation in `docs/README_assignment1.md`.
