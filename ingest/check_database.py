"""Prove that GitHub Actions can write to the database.

Keeps one row in stg.connection_check with the time of the last run. The risk
check in docs/backlog.md (task 4) reads it from Power BI with DirectQuery.
"""

from __future__ import annotations

from contextlib import closing
from pathlib import Path

from database import connect

TABLE_SCRIPT = Path(__file__).resolve().parents[1] / "sql" / "001_connection_check.sql"
SAVE_TIME = """
UPDATE stg.connection_check SET checked_at_utc = SYSUTCDATETIME() WHERE check_id = 1;
IF @@ROWCOUNT = 0
    INSERT INTO stg.connection_check (check_id, checked_at_utc) VALUES (1, SYSUTCDATETIME());
"""


def main() -> None:
    # Closing matters: an open connection stops the free database from pausing.
    with closing(connect()) as connection, closing(connection.cursor()) as cursor:
        cursor.execute(TABLE_SCRIPT.read_text(encoding="utf-8"))
        cursor.execute(SAVE_TIME)
        connection.commit()
        cursor.execute("SELECT checked_at_utc FROM stg.connection_check WHERE check_id = 1")
        print(f"Connected. stg.connection_check says {cursor.fetchone()[0]} UTC")


if __name__ == "__main__":
    main()
