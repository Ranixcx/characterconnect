
import os
import json
import argparse
import http.client

import psycopg2
from psycopg2.extras import Json
from urllib.parse import urlencode


def fetch_job_postings(title, location, limit):

    api_host = os.environ["JOBS_API_HOST"].strip()
    api_key = os.environ["JOBS_API_KEY"].strip()

    if not api_key or api_key == "YOUR_ACTUAL_API_KEY":
        raise ValueError(
            "Please configure a valid JOBS_API_KEY in your .env file"
        )

    params = urlencode({
        "time_frame": "24h",
        "limit": limit,
        "offset": 0,
        "description_format": "text",
        "title": title,
        "location": location
    })

    headers = {
        "x-rapidapi-key": api_key,
        "x-rapidapi-host": api_host
    }

    print(f"API host: {api_host}")
    print(f"Searching for: {title}")
    print(f"Location: {location}")
    print(f"Requested limit: {limit}")

    conn = http.client.HTTPSConnection(
        api_host,
        timeout=60
    )

    try:
        conn.request(
            "GET",
            f"/active-jb?{params}",
            headers=headers
        )

        response = conn.getresponse()
        data = response.read()

        print(f"API response status: {response.status}")

        if response.status != 200:

            error_body = data.decode(
                "utf-8",
                errors="replace"
            )

            error_body = error_body.replace(
                api_key,
                "[REDACTED]"
            )

            raise RuntimeError(
                f"API request failed: HTTP {response.status}\n"
                f"Reason: {response.reason}\n"
                f"API response: {error_body}"
            )

        postings = json.loads(data.decode("utf-8"))

    finally:
        conn.close()

    if not isinstance(postings, list):
        raise ValueError("Unexpected API response format")

    if not postings:
        raise ValueError("API returned no job postings")

    print(f"Retrieved {len(postings)} job postings")

    return postings


def load_to_bronze(postings):

    unique_postings = {}

    for posting in postings:

        if not isinstance(posting, dict):
            raise ValueError("Invalid job posting record")

        posting_id = posting.get("id")

        if posting_id is None or not str(posting_id).strip():
            raise ValueError("Job posting has no ID")

        unique_postings[str(posting_id)] = posting

    conn = psycopg2.connect(
        host=os.getenv(
            "POSTGRES_HOST",
            "character_job_postgres"
        ),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"]
    )

    query = """
        INSERT INTO bronze.raw_job_postings AS existing (
            source_posting_id,
            source_name,
            payload
        )
        VALUES (%s, %s, %s)

        ON CONFLICT (source_name, source_posting_id)
        DO UPDATE SET
            payload = EXCLUDED.payload,
            ingested_at = NOW()

        WHERE existing.payload
            IS DISTINCT FROM EXCLUDED.payload;
    """

    try:
        with conn:
            with conn.cursor() as cursor:

                changed = 0

                for posting_id, posting in unique_postings.items():

                    cursor.execute(
                        query,
                        (
                            posting_id,
                            "linkedin_rapidapi",
                            Json(posting)
                        )
                    )

                    changed += cursor.rowcount

        print(f"Unique postings: {len(unique_postings)}")
        print(f"Inserted or updated: {changed}")
        print("Bronze ingestion successful")

    finally:
        conn.close()


def main():

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--title",
        default="Data Engineer"
    )

    parser.add_argument(
        "--location",
        default='"United States" OR "United Kingdom"'
    )

    parser.add_argument(
        "--limit",
        type=int,
        default=10
    )

    args = parser.parse_args()

    postings = fetch_job_postings(
        args.title,
        args.location,
        args.limit
    )

    load_to_bronze(postings)


if __name__ == "__main__":
    main()
