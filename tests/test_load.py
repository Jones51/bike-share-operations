import gzip
import sys
import tempfile
import unittest
from datetime import datetime
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ingest"))
import load  # noqa: E402

HEADER = ",".join(load.COLUMNS)
ROW = "2026-12-28T01:17:00Z,bikesampa,abc,1 - Praça,-23.5,-46.61234567,0,5,1,,"


class Files(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.data = Path(folder.name)

    def write(self, name: str, *lines: str) -> Path:
        path = self.data / "snapshots" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(gzip.compress("\n".join(lines).encode("utf-8")))
        return path

    def test_reads_a_row_with_types_and_empty_values(self):
        path = self.write("date=2026-12-28/011700_bikesampa.csv.gz", HEADER, ROW)
        expected = ("f", datetime(2026, 12, 28, 1, 17), "bikesampa", "abc", "1 - Praça")
        expected += (Decimal("-23.500000"), Decimal("-46.612346"), 0, 5, 1, None, None)
        self.assertEqual(load.read_snapshot(path, "f"), [expected])

    def test_removes_outer_spaces_from_names(self):
        path = self.write("date=2026-12-28/x.csv.gz", HEADER, ROW.replace("1 - Praça", " 1 - Praça "))
        self.assertEqual(load.read_snapshot(path, "x")[0][4], "1 - Praça")

    def test_refuses_files_outside_the_contract(self):
        cases = {
            "other columns": ("a,b", "1,2"),
            "no stations": (HEADER,),
            "text in a number": (HEADER, ROW.replace(",0,5,", ",x,5,")),
            "negative count": (HEADER, ROW.replace(",0,5,", ",-1,5,")),
            "count too large": (HEADER, ROW.replace(",0,5,", ",0,32768,")),
            "flag other than 0 or 1": (HEADER, ROW.replace(",5,1,", ",5,2,")),
            "unknown network": (HEADER, ROW.replace("bikesampa", "other")),
            "name with only spaces": (HEADER, ROW.replace("1 - Praça", "  ")),
            "long station id": (HEADER, ROW.replace(",abc,", f",{'a' * 33},")),
            "position off the map": (HEADER, ROW.replace("-23.5", "-2350")),
            "position not a number": (HEADER, ROW.replace("-23.5", "NaN")),
            "repeated station": (HEADER, ROW, ROW),
            "short row": (HEADER, "2026-12-28T01:17:00Z,bikesampa"),
        }
        for case, lines in cases.items():
            with self.subTest(case), self.assertRaises(load.FileError):
                load.read_snapshot(self.write("date=2026-12-28/x.csv.gz", *lines), "x")

    def test_refuses_a_damaged_file(self):
        path = self.write("date=2026-12-28/x.csv.gz", HEADER, ROW)
        path.write_bytes(path.read_bytes()[:-12])
        with self.assertRaises(load.FileError):
            load.read_snapshot(path, "x")

    def test_lists_only_new_files_from_oldest_to_newest(self):
        for name in ("date=2026-12-28/01_a.csv.gz", "date=2026-12-27/23_a.csv.gz", "date=2026-12-27/22_a.csv.gz"):
            self.write(name, HEADER)
        found = load.new_files(self.data, {"snapshots/date=2026-12-27/22_a.csv.gz"})
        self.assertEqual(
            [name for name, _ in found],
            ["snapshots/date=2026-12-27/23_a.csv.gz", "snapshots/date=2026-12-28/01_a.csv.gz"],
        )


if __name__ == "__main__":
    unittest.main()
