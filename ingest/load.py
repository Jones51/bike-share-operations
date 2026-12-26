"""Load the snapshot files that are not in the database yet.

Applies the numbered scripts in sql/ first, so the database always matches the
code. The files follow docs/data-contract.md.
"""

from __future__ import annotations

import argparse
import csv
import gzip
import sys
from contextlib import closing
from datetime import datetime
from decimal import Decimal
from pathlib import Path

from collect import COLUMNS
from database import connect

SQL_FOLDER = Path(__file__).resolve().parents[1] / "sql"
FILES_PER_BATCH = 50
STAGE_ROWS = f"""
INSERT INTO stg.station_snapshot (file_path, {", ".join(COLUMNS)})
VALUES ({", ".join("?" * (len(COLUMNS) + 1))})
"""


class FileError(Exception):
    """A file that does not follow the data contract."""


def _moment(value: str) -> datetime:
    return datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ")


def _optional(convert, value: str):
    return None if value == "" else convert(value)


def read_snapshot(path: Path, name: str) -> list[tuple]:
    """Read one file as rows ready for stg.station_snapshot."""
    try:
        with gzip.open(path, "rt", encoding="utf-8", newline="") as file:
            reader = csv.DictReader(file)
            if tuple(reader.fieldnames or ()) != COLUMNS:
                raise FileError(f"{name}: unexpected columns {reader.fieldnames}")
            rows = [
                (
                    name,
                    _moment(row["captured_at_utc"]),
                    row["network_id"],
                    row["station_id"],
                    row["station_name"],
                    Decimal(row["latitude"]).quantize(Decimal("0.000001")),
                    Decimal(row["longitude"]).quantize(Decimal("0.000001")),
                    int(row["bikes"]),
                    int(row["free_docks"]),
                    _optional(int, row["is_renting"]),
                    _optional(int, row["is_returning"]),
                    _optional(_moment, row["reported_at_utc"]),
                )
                for row in reader
            ]
    except (OSError, EOFError, ValueError, ArithmeticError, TypeError) as error:
        raise FileError(f"{name}: {error!r}") from error
    if not rows:
        raise FileError(f"{name}: no stations")
    return rows


def new_files(data: Path, loaded: set[str]) -> list[tuple[str, Path]]:
    """Files not loaded yet, oldest first."""
    found = ((path.relative_to(data).as_posix(), path) for path in data.glob("snapshots/date=*/*.csv.gz"))
    return sorted((name, path) for name, path in found if name not in loaded)


def apply_scripts(cursor) -> None:
    for script in sorted(SQL_FOLDER.glob("[0-9]*.sql")):
        cursor.execute(script.read_text(encoding="utf-8"))


def load_batch(connection, cursor, rows: list[tuple]) -> int:
    cursor.execute("DELETE FROM stg.station_snapshot")
    cursor.executemany(STAGE_ROWS, rows)
    cursor.execute("EXEC stg.load_snapshots")
    added = cursor.fetchone()[0]
    connection.commit()
    return added


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data", type=Path, required=True, help="folder that holds snapshots/")
    data = parser.parse_args(argv).data

    # Closing matters: an open connection stops the free database from pausing.
    with closing(connect()) as connection, closing(connection.cursor()) as cursor:
        apply_scripts(cursor)
        connection.commit()
        cursor.execute("SELECT file_path FROM stg.loaded_file")
        files = new_files(data, {row[0] for row in cursor.fetchall()})

        failures = added = 0
        for start in range(0, len(files), FILES_PER_BATCH):
            rows = []
            for name, path in files[start : start + FILES_PER_BATCH]:
                # One bad file must not hold back the others. It is tried again next time.
                try:
                    rows += read_snapshot(path, name)
                except FileError as error:
                    print(f"FAILED {error}", file=sys.stderr)
                    failures += 1
            if rows:
                added += load_batch(connection, cursor, rows)

        cursor.execute("SELECT MAX(captured_at_utc) FROM gold.fact_station_status")
        print(f"{len(files) - failures} new files, {added} rows added, last capture {cursor.fetchone()[0]} UTC")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
