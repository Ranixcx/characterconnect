import os
import psycopg2


def validate_bronze():

    expected_counts = {
        "raw_characters": 2125,
        "raw_traits": 525,
        "raw_character_scores": 1115625,
        "raw_occupations": 891,
        "raw_onet_traits": 21,
        "raw_occupation_scores": 18711,
    }

    connection = psycopg2.connect(
        host=os.environ["POSTGRES_HOST"],
        port=os.environ.get("POSTGRES_PORT", "5432"),
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"],
    )

    try:
        with connection.cursor() as cursor:

            for table, expected in expected_counts.items():

                cursor.execute(
                    f"SELECT COUNT(*) FROM bronze.{table}"
                )

                actual = cursor.fetchone()[0]

                if actual != expected:
                    raise ValueError(
                        f"{table}: expected {expected}, "
                        f"found {actual}"
                    )

                print(f"[PASS] {table}: {actual:,} rows")

            cursor.execute("""
                SELECT COUNT(*)
                FROM bronze.raw_character_scores
                WHERE score IS NULL
                   OR score < 0
                   OR score > 100
            """)

            invalid_scores = cursor.fetchone()[0]

            if invalid_scores > 0:
                raise ValueError(
                    f"Found {invalid_scores} invalid scores"
                )

            print("[PASS] Character score range")

            cursor.execute("""
                SELECT COUNT(*)
                FROM bronze.raw_character_scores AS s
                LEFT JOIN bronze.raw_characters AS c
                    ON s.character_code = c.character_code
                LEFT JOIN bronze.raw_traits AS t
                    ON s.trait_id = t.trait_id
                WHERE c.character_code IS NULL
                   OR t.trait_id IS NULL
            """)

            orphan_records = cursor.fetchone()[0]

            if orphan_records > 0:
                raise ValueError(
                    f"Found {orphan_records} orphan records"
                )

            print("[PASS] Referential integrity")

            print("All Bronze quality checks passed.")

    finally:
        connection.close()


if __name__ == "__main__":
    validate_bronze()