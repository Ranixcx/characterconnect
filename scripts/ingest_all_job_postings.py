import argparse
import subprocess
import sys
import time

from pathlib import Path


SCRIPT_DIR = Path(__file__).resolve().parent

DEFAULT_TITLES = [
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


def ingest_all(titles, location, limit):

    for index, title in enumerate(titles, start=1):

        print(
            f"[{index}/{len(titles)}] "
            f"Ingesting: {title}",
            flush=True
        )

        command = [
            sys.executable,
            str(SCRIPT_DIR / "ingest_job_postings.py"),
            "--title", title,
            "--location", location,
            "--limit", str(limit)
        ]

        subprocess.run(command, check=True)

        if index < len(titles):
            time.sleep(2)

    print(
        "All job posting searches completed successfully.",
        flush=True
    )


if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--titles",
        nargs="+",
        default=DEFAULT_TITLES
    )

    parser.add_argument(
        "--location",
        default="United States"
    )

    parser.add_argument(
        "--limit",
        type=int,
        default=10
    )

    args = parser.parse_args()

    ingest_all(
        args.titles,
        args.location,
        args.limit
    )