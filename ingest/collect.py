"""Capture the current state of every bike-share station and save it as files.

One gzip CSV per city and capture:
    <out>/snapshots/date=YYYY-MM-DD/<HHMMSS>_<network>.csv.gz   (UTC)

Uses only the Python standard library. The columns are defined in
docs/data-contract.md.
"""

from __future__ import annotations

import argparse
import csv
import gzip
import http.client
import io
import json
import sys
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

API_URL = "https://api.citybik.es/v2/networks/{network}"
NETWORKS = ("bikesampa", "bikerio")
COLUMNS = (
    "captured_at_utc",
    "network_id",
    "station_id",
    "station_name",
    "latitude",
    "longitude",
    "bikes",
    "free_docks",
    "is_renting",
    "is_returning",
    "reported_at_utc",
)
# A capture with fewer stations than this is treated as an API problem.
MIN_STATIONS = 50


class CaptureError(Exception):
    """The API answered with something that must not be stored."""


def fetch(network: str, attempts: int = 3, wait_seconds: float = 5.0) -> dict:
    """Download one network, retrying on temporary failures."""
    request = urllib.request.Request(
        API_URL.format(network=network), headers={"User-Agent": "bike-share-operations"}
    )
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        # OSError covers refused, reset and timed out connections, also while reading.
        except (OSError, http.client.HTTPException, json.JSONDecodeError) as error:
            if attempt == attempts:
                raise CaptureError(f"{network}: {error!r}") from error
            time.sleep(wait_seconds * attempt)
    raise AssertionError("unreachable")


def _flag(value: object) -> str:
    return "" if value is None else str(int(bool(value)))


def _reported_at(value: str | None) -> str:
    """The operator's own timestamp, in UTC. Empty when the operator sends none."""
    if not value:
        return ""
    moment = datetime.fromisoformat(value)
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=timezone.utc)
    return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def to_rows(payload: dict, captured_at: datetime) -> list[dict]:
    """Turn an API answer into rows, refusing one that is incomplete."""
    network = payload["network"]
    stations = network["stations"]
    if len(stations) < MIN_STATIONS:
        raise CaptureError(f"{network['id']}: only {len(stations)} stations")

    rows = []
    for station in stations:
        extra = station.get("extra") or {}
        rows.append(
            {
                "captured_at_utc": captured_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
                "network_id": network["id"],
                "station_id": station["id"],
                "station_name": station["name"],
                "latitude": station["latitude"],
                "longitude": station["longitude"],
                "bikes": station["free_bikes"],
                "free_docks": station["empty_slots"],
                "is_renting": _flag(extra.get("renting")),
                "is_returning": _flag(extra.get("returning")),
                # station["timestamp"] is the time of the API's own poll, so it is not used.
                "reported_at_utc": _reported_at(extra.get("last_updated")),
            }
        )

    ids = {row["station_id"] for row in rows}
    if len(ids) != len(rows):
        raise CaptureError(f"{network['id']}: duplicated station ids")
    if any(not isinstance(r[c], int) or r[c] < 0 for r in rows for c in ("bikes", "free_docks")):
        raise CaptureError(f"{network['id']}: missing or negative counts")
    return sorted(rows, key=lambda row: row["station_id"])


def write_snapshot(rows: list[dict], out: Path, captured_at: datetime) -> Path:
    folder = out / "snapshots" / f"date={captured_at:%Y-%m-%d}"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{captured_at:%H%M%S}_{rows[0]['network_id']}.csv.gz"
    text = io.StringIO()
    writer = csv.DictWriter(text, fieldnames=COLUMNS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    path.write_bytes(gzip.compress(text.getvalue().encode("utf-8"), mtime=0))
    return path


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=Path("data"))
    out = parser.parse_args(argv).out

    captured_at = datetime.now(timezone.utc).replace(microsecond=0)
    failures = 0
    for network in NETWORKS:
        # One city failing must not lose the other one.
        try:
            rows = to_rows(fetch(network), captured_at)
        except (CaptureError, KeyError, ValueError) as error:
            print(f"FAILED {network}: {error!r}", file=sys.stderr)
            failures += 1
            continue
        path = write_snapshot(rows, out, captured_at)
        print(f"{path}: {len(rows)} stations, {path.stat().st_size} bytes")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
