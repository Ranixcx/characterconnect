
import argparse
import csv
import html
import math
import os

from pathlib import Path

import psycopg2
from psycopg2.extras import execute_values


PROJECT_DIR = Path(__file__).resolve().parents[1]

DEFAULT_FILE = (
    PROJECT_DIR
    / "data"
    / "raw"
    / "similarity"
    / "trait_scores_df.csv"
)


def read_similarity_file(filepath):

    records = []
    seen = set()

    with open(filepath, encoding="utf-8-sig", newline="") as file:

        reader = csv.DictReader(file)

        required_columns = {
            "ID",
            "trait_low",
            "trait_high",
            "ONET_trait",
            "score"
        }

        if not required_columns.issubset(reader.fieldnames or []):
            raise ValueError("Missing required CSV columns")

        for row in reader:

            trait_id = int(row["ID"])
            trait_low = html.unescape(row["trait_low"]).strip()
            trait_high = html.unescape(row["trait_high"]).strip()
            onet_trait = row["ONET_trait"].strip()
            score = float(row["score"])

            key = (trait_id, onet_trait)

            if key in seen:
                raise ValueError(f"Duplicate trait pair: {key}")

            if not 1 <= trait_id <= 525:
                raise ValueError(f"Invalid trait ID: {trait_id}")

            if not math.isfinite(score) or not -1 <= score <= 1:
                raise ValueError(f"Invalid similarity: {score}")

            if not trait_low or not trait_high or not onet_trait:
                raise ValueError(f"Missing trait definition: {key}")

            seen.add(key)

            records.append((
                trait_id,
                trait_low,
                trait_high,
                onet_trait,
                score,
                "WORD2VEC_DIRECTIONAL"
            ))

    if len(records) != 525 * 21:
        raise ValueError(
            f"Expected 11025 rows, found {len(records)}"
        )

    print(f"CSV records validated: {len(records)}")

    return records


def load_similarity(records):

    connection = psycopg2.connect(
        host=os.getenv(
            "POSTGRES_HOST",
            "character_job_postgres"
        ),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"]
    )

    try:

        with connection:

            with connection.cursor() as cursor:

                cursor.execute("""
                    SELECT
                        trait_id,
                        trait_low,
                        trait_high
                    FROM bronze.raw_traits
                """)

                existing_traits = {
                    row[0]: (
                        row[1].strip().casefold(),
                        row[2].strip().casefold()
                    )
                    for row in cursor.fetchall()
                }

                cursor.execute("""
                    SELECT name
                    FROM bronze.raw_onet_traits
                """)

                existing_onet_traits = {
                    row[0].strip()
                    for row in cursor.fetchall()
                }

                mismatches = set()

                for record in records:

                    trait_id, low, high, onet, score, method = record

                    expected = existing_traits.get(trait_id)

                    actual = (
                        low.casefold(),
                        high.casefold()
                    )

                    if expected != actual:
                        mismatches.add(
                            (trait_id, expected, actual)
                        )

                    if onet not in existing_onet_traits:
                        raise ValueError(
                            f"Unknown O*NET trait: {onet}"
                        )

                if mismatches:

                    print("Trait definition mismatches:")

                    for mismatch in sorted(
                        mismatches,
                        key=lambda item: item[0]
                    ):
                        print(mismatch)

                    raise ValueError(
                        f"{len(mismatches)} mismatched trait definitions"
                    )

                expected_pairs = {
                    (trait_id, onet_trait)
                    for trait_id in existing_traits
                    for onet_trait in existing_onet_traits
                }

                actual_pairs = {
                    (record[0], record[3])
                    for record in records
                }

                if actual_pairs != expected_pairs:
                    raise ValueError(
                        "Incomplete similarity matrix coverage"
                    )

                print("Trait definitions match existing Bronze data")
                print("Complete trait-pair coverage confirmed")

                execute_values(
                    cursor,
                    """
                    INSERT INTO bronze.raw_directional_similarity
                    AS existing (
                        trait_id,
                        trait_low,
                        trait_high,
                        onet_trait,
                        similarity_score,
                        method
                    )
                    VALUES %s

                    ON CONFLICT (trait_id, onet_trait)

                    DO UPDATE SET
                        trait_low = EXCLUDED.trait_low,
                        trait_high = EXCLUDED.trait_high,
                        similarity_score = EXCLUDED.similarity_score,
                        method = EXCLUDED.method

                    WHERE ROW(
                        existing.trait_low,
                        existing.trait_high,
                        existing.similarity_score,
                        existing.method
                    )

                    IS DISTINCT FROM ROW(
                        EXCLUDED.trait_low,
                        EXCLUDED.trait_high,
                        EXCLUDED.similarity_score,
                        EXCLUDED.method
                    )
                    """,
                    records,
                    page_size=1000
                )

                cursor.execute("""
                    SELECT COUNT(*)
                    FROM bronze.raw_directional_similarity
                """)

                count = cursor.fetchone()[0]

                if count != 11025:
                    raise ValueError(
                        f"Unexpected Bronze row count: {count}"
                    )

                print(f"Bronze similarity records: {count}")

        print("Similarity ingestion successful")

    finally:
        connection.close()


if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--file",
        type=Path,
        default=DEFAULT_FILE
    )

    args = parser.parse_args()

    records = read_similarity_file(args.file)

    load_similarity(records)
