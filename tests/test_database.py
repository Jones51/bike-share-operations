import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ingest"))
import database  # noqa: E402

SETTINGS = {
    "AZURE_SQL_SERVER": "example.database.windows.net",
    "AZURE_SQL_DATABASE": "sqldb-bike-share",
    "AZURE_SQL_USER": "bike_loader",
    "AZURE_SQL_PASSWORD": "a;b}c",
}


class ConnectionString(unittest.TestCase):
    def test_protects_special_characters_and_keeps_encryption(self):
        text = database.connection_string(SETTINGS)
        self.assertIn("PWD={a;b}}c};", text)
        self.assertIn("Encrypt=yes;TrustServerCertificate=no;", text)

    def test_names_the_missing_settings_only(self):
        with self.assertRaises(SystemExit) as caught:
            database.connection_string({**SETTINGS, "AZURE_SQL_USER": ""})
        self.assertEqual(str(caught.exception), "Missing settings: AZURE_SQL_USER")


if __name__ == "__main__":
    unittest.main()
