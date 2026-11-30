
from datetime import datetime, timedelta, timezone

from airflow.sdk import DAG, Param

from airflow.providers.standard.operators.bash import (
    BashOperator
)

from airflow.providers.standard.operators.empty import (
    EmptyOperator
)


PROJECT_DIR = "/opt/airflow/characterconnect"

DBT_DIR = f"{PROJECT_DIR}/characterconnect_dbt"

DBT = "/home/airflow/dbt-venv/bin/dbt"

DBT_ARGS = (
    f"--project-dir {DBT_DIR} "
    f"--profiles-dir {DBT_DIR} "
    "--log-path /tmp/characterconnect_dbt/logs "
    "--target-path /tmp/characterconnect_dbt/target"
)


DEFAULT_JOB_TITLES = [
    "Data Engineer",
    "Data Scientist",
    "Software Engineer",
    "Database Administrator",
    "Database Architect",
    "QA Engineer",
    "Clinical Data Manager",
    "Data Entry Clerk",
    "Heavy Truck Driver",
    "Forklift Operator"
]


default_args = {
    "owner": "characterconnect",
    "retries": 1,
    "retry_delay": timedelta(minutes=2)
}


with DAG(

    dag_id="characterconnect_pipeline",

    description=(
        "CharacterConnect automated Medallion pipeline: "
        "static datasets, LinkedIn API, semantic similarity, "
        "dbt transformations, quality tests and Gold publication"
    ),

    default_args=default_args,

    start_date=datetime(
        2026, 11, 30,
        tzinfo=timezone.utc
    ),

    schedule="@daily",

    catchup=False,

    max_active_runs=1,

    tags=[
        "characterconnect",
        "data-engineering",
        "dbt",
        "medallion"
    ],

    params={

        "data_dir": Param(
            f"{PROJECT_DIR}/data/raw/clean",
            type="string",
            description="Directory containing static source CSVs"
        ),

        "similarity_file": Param(
            f"{PROJECT_DIR}/data/raw/similarity/trait_scores_df.csv",
            type="string",
            description="Precomputed semantic similarity matrix"
        ),

        "refresh_jobs": Param(
            True,
            type="boolean",
            description="Fetch new job postings from the API"
        ),

        "job_titles": Param(
            DEFAULT_JOB_TITLES,
            type="array",
            items={"type": "string"},
            minItems=1,
            description="Occupation titles to search"
        ),

        "job_location": Param(
            "United States",
            type="string",
            description="Job search location"
        ),

        "job_limit": Param(
            10,
            type="integer",
            minimum=1,
            maximum=10,
            description="Maximum advertisements per search"
        )

    }

) as dag:


    start = EmptyOperator(
        task_id="start"
    )


    ingest_static_data = BashOperator(

        task_id="ingest_static_data",

        bash_command=(
            f"python {PROJECT_DIR}/scripts/"
            'ingest_static_data.py --data-dir "$DATA_DIR"'
        ),

        env={
            "DATA_DIR": "{{ params.data_dir }}"
        },

        append_env=True

    )


    ingest_similarity = BashOperator(

        task_id="ingest_similarity",

        bash_command=(
            f"python {PROJECT_DIR}/scripts/"
            'ingest_similarity.py --file "$SIMILARITY_FILE"'
        ),

        env={
            "SIMILARITY_FILE": "{{ params.similarity_file }}"
        },

        append_env=True

    )


    ingest_job_postings = BashOperator(

        task_id="ingest_job_postings",

        bash_command="""
        if [ "$REFRESH_JOBS" = "True" ]; then

            python - <<'PYTHON'
import json
import os
import subprocess
import sys

titles = json.loads(os.environ["JOB_TITLES"])

command = [
    sys.executable,
    "/opt/airflow/characterconnect/scripts/ingest_all_job_postings.py",
    "--location", os.environ["JOB_LOCATION"],
    "--limit", os.environ["JOB_LIMIT"],
    "--titles", *titles
]

subprocess.run(command, check=True)
PYTHON

        else

            echo "API refresh disabled. Reusing existing Bronze postings."

        fi
        """,

        env={

            "REFRESH_JOBS": "{{ params.refresh_jobs }}",

            "JOB_TITLES": "{{ params.job_titles | tojson }}",

            "JOB_LOCATION": "{{ params.job_location }}",

            "JOB_LIMIT": "{{ params.job_limit }}"

        },

        append_env=True,

        retries=0

    )


    validate_bronze = BashOperator(

        task_id="validate_bronze",

        bash_command=(
            f"python {PROJECT_DIR}/scripts/validate_bronze.py"
        )

    )


    dbt_seed = BashOperator(

        task_id="dbt_seed",

        bash_command=f"{DBT} seed {DBT_ARGS}"

    )


    dbt_run = BashOperator(

        task_id="dbt_run",

        bash_command=f"{DBT} run {DBT_ARGS}"

    )


    dbt_test = BashOperator(

        task_id="dbt_test",

        bash_command=f"{DBT} test {DBT_ARGS}"

    )


    publish_dimensions = BashOperator(

        task_id="publish_dimensions",

        bash_command=(
            f"{DBT} run-operation "
            f"publish_dimensions {DBT_ARGS}"
        )

    )


    publish_postings = BashOperator(

        task_id="publish_postings",

        bash_command=(
            f"{DBT} run-operation "
            f"publish_postings {DBT_ARGS}"
        )

    )


    publish_facts = BashOperator(

        task_id="publish_facts",

        bash_command=(
            f"{DBT} run-operation "
            f"publish_facts {DBT_ARGS}"
        )

    )


    start >> ingest_static_data

    start >> ingest_job_postings

    ingest_static_data >> ingest_similarity

    ingest_similarity >> validate_bronze

    [validate_bronze, ingest_job_postings] >> dbt_seed

    (
        dbt_seed
        >> dbt_run
        >> dbt_test
        >> publish_dimensions
        >> publish_postings
        >> publish_facts
    )
