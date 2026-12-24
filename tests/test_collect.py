import csv
import gzip
import sys
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ingest"))
import collect  # noqa: E402

NOW = datetime(2026, 12, 24, 18, 30, tzinfo=timezone.utc)


def payload(count=60, network="bikesampa", **changes):
    stations = [
        {
            "id": f"s{i:03}",
            "name": f"{i} - Praça {i}",
            "latitude": -23.5,
            "longitude": -46.6,
            "timestamp": "2026-12-24T18:29:24.668384+00:00Z",
            "free_bikes": 3,
            "empty_slots": 9,
            "extra": {"renting": 1, "returning": 0, "last_updated": "2026-12-24T18:27:54"},
        }
        for i in range(count)
    ]
    stations[0].update(changes)
    return {"network": {"id": network, "stations": stations}}


class ToRows(unittest.TestCase):
    def test_maps_columns(self):
        row = collect.to_rows(payload(), NOW)[0]
        self.assertEqual(tuple(row), collect.COLUMNS)
        self.assertEqual(row["captured_at_utc"], "2026-12-24T18:30:00Z")
        self.assertEqual(row["reported_at_utc"], "2026-12-24T18:27:54Z")
        self.assertEqual((row["is_renting"], row["is_returning"]), ("1", "0"))

    def test_optional_fields_can_be_missing(self):
        row = collect.to_rows(payload(extra={}), NOW)[0]
        self.assertEqual((row["is_renting"], row["reported_at_utc"]), ("", ""))

    def test_refuses_bad_answers(self):
        for bad in (
            payload(count=10),
            payload(free_bikes=None),
            payload(empty_slots=-1),
            payload(id="s001"),
        ):
            with self.assertRaises(collect.CaptureError):
                collect.to_rows(bad, NOW)


class Files(unittest.TestCase):
    def test_round_trip_keeps_accents(self):
        with tempfile.TemporaryDirectory() as folder:
            path = collect.write_snapshot(collect.to_rows(payload(), NOW), Path(folder), NOW)
            self.assertEqual(path.name, "183000_bikesampa.csv.gz")
            self.assertEqual(path.parent.name, "date=2026-12-24")
            with gzip.open(path, "rt", encoding="utf-8", newline="") as file:
                rows = list(csv.DictReader(file))
        self.assertEqual(len(rows), 60)
        self.assertEqual(rows[0]["station_name"], "0 - Praça 0")

    def test_one_city_failing_keeps_the_other(self):
        def fetch(network):
            if network == "bikerio":
                raise collect.CaptureError("down")
            return payload(network=network)

        with tempfile.TemporaryDirectory() as folder, mock.patch.object(collect, "fetch", fetch):
            self.assertEqual(collect.main(["--out", folder]), 1)
            self.assertEqual(len(list(Path(folder).rglob("*.csv.gz"))), 1)


if __name__ == "__main__":
    unittest.main()
