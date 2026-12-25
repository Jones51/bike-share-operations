"""Prove that GitHub Actions can write to the database.

Keeps one row in gold.connection_check with the time of the last run. The risk
check in docs/backlog.md (task 4) reads it from Power BI with DirectQuery.
"""

from __future__ import annotations

from contextlib import closing

from database import connect

STATEMENTS = (
    "IF SCHEMA_ID('gold') IS NULL EXEC('CREATE SCHEMA gold')",
    """
    IF OBJECT_ID('gold.connection_check') IS NULL
        CREATE TABLE gold.connection_check (
            check_id tinyint NOT NULL CONSTRAINT pk_connection_check PRIMARY KEY,
            checked_at_utc datetime2(0) NOT NULL
        )
    """,
    """
    UPDATE gold.connection_check SET checked_at_utc = SYSUTCDATETIME() WHERE check_id = 1;
    IF @@ROWCOUNT = 0
        INSERT INTO gold.connection_check (check_id, checked_at_utc) VALUES (1, SYSUTCDATETIME());
    """,
)


def main() -> None:
    # Closing matters: an open connection stops the free database from pausing.
    with closing(connect()) as connection, closing(connection.cursor()) as cursor:
        for statement in STATEMENTS:
            cursor.execute(statement)
        connection.commit()
        cursor.execute("SELECT checked_at_utc FROM gold.connection_check WHERE check_id = 1")
        print(f"Connected. gold.connection_check says {cursor.fetchone()[0]} UTC")


if __name__ == "__main__":
    main()
