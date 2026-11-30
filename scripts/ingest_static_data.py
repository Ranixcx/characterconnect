
import os
import argparse
from pathlib import Path

import psycopg2
from psycopg2 import sql

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DATA_DIR = PROJECT_ROOT / "data" / "raw" / "clean"

DATASETS = [
    (
        "characters.csv",
        "raw_characters",
        ["character_code", "name", "work_code", "work_name"],
        ["character_code"],
        2125
    ),
    (
        "traits.csv",
        "raw_traits",
        ["trait_id", "trait_low", "trait_high"],
        ["trait_id"],
        525
    ),
    (
        "scores_long.csv",
        "raw_character_scores",
        ["character_code", "trait_id", "score"],
        ["character_code", "trait_id"],
        1115625
    ),
    (
        "jobs.csv",
        "raw_occupations",
        ["onet_code", "title"],
        ["onet_code"],
        891
    ),
    (
        "onet_traits.csv",
        "raw_onet_traits",
        ["name"],
        ["name"],
        21
    ),
    (
        "importance.csv",
        "raw_occupation_scores",
        ["onet_code", "trait_name", "importance"],
        ["onet_code", "trait_name"],
        18711
    )
]


def get_connection():
    return psycopg2.connect(
        host=os.getenv("POSTGRES_HOST", "character_job_postgres"),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"]
    )


def load_dataset(cursor, data_dir, dataset):

    filename, table, columns, keys, expected_rows = dataset

    file_path = data_dir / filename

    if not file_path.is_file():
        raise FileNotFoundError(f"Missing file: {file_path}")

    destination = sql.Identifier("bronze", table)
    temporary = sql.Identifier(f"tmp_{table}")

    column_list = sql.SQL(", ").join(map(sql.Identifier, columns))
    key_list = sql.SQL(", ").join(map(sql.Identifier, keys))

    cursor.execute(
        sql.SQL("""
            CREATE TEMP TABLE {}
            (LIKE {} INCLUDING DEFAULTS)
            ON COMMIT DROP
        """).format(temporary, destination)
    )

    copy_query = sql.SQL("""
        COPY {} ({})
        FROM STDIN WITH (FORMAT CSV, HEADER TRUE)
    """).format(temporary, column_list)

    with file_path.open("r", encoding="utf-8-sig") as file:
        cursor.copy_expert(copy_query.as_string(cursor), file)

    cursor.execute(
        sql.SQL("SELECT COUNT(*) FROM {}").format(temporary)
    )

    row_count = cursor.fetchone()[0]

    if row_count != expected_rows:
        raise ValueError(
            f"{filename}: expected {expected_rows} rows, "
            f"found {row_count}"
        )

    cursor.execute(
        sql.SQL("""
            SELECT 1
            FROM {}
            GROUP BY {}
            HAVING COUNT(*) > 1
            LIMIT 1
        """).format(temporary, key_list)
    )

    if cursor.fetchone():
        raise ValueError(f"Duplicate keys in {filename}")

    update_columns = [
        column for column in columns if column not in keys
    ]

    if update_columns:
        assignments = sql.SQL(", ").join(
            sql.SQL("{} = EXCLUDED.{}").format(
                sql.Identifier(column),
                sql.Identifier(column)
            )
            for column in update_columns
        )

        conflict_action = sql.SQL(
            "DO UPDATE SET {}"
        ).format(assignments)

    else:
        conflict_action = sql.SQL("DO NOTHING")

    cursor.execute(
        sql.SQL("""
            INSERT INTO {} ({})
            SELECT {} FROM {}
            ON CONFLICT ({}) {}
        """).format(
            destination,
            column_list,
            column_list,
            temporary,
            key_list,
            conflict_action
        )
    )

    print(f"[OK] {filename}: {row_count:,} rows processed")


def ingest(data_dir):

    connection = get_connection()

    try:
        with connection:
            with connection.cursor() as cursor:

                for dataset in DATASETS:
                    load_dataset(cursor, data_dir, dataset)

                cursor.execute("""
                    SELECT COUNT(*)
                    FROM bronze.raw_character_scores
                    WHERE score IS NULL
                       OR score < 0
                       OR score > 100
                """)

                invalid_scores = cursor.fetchone()[0]

                if invalid_scores:
                    raise ValueError(
                        f"Found {invalid_scores} invalid scores"
                    )

        print("\nAll datasets successfully loaded.")
        print("Data quality checks passed.")

    finally:
        connection.close()


if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--data-dir",
        type=Path,
        default=DEFAULT_DATA_DIR
    )

    args = parser.parse_args()

    ingest(args.data_dir)
