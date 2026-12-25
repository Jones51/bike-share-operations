"""Open a connection to the Azure SQL database.

The address and the login come from environment variables, filled from GitHub
secrets. The free database pauses when idle, and the first connection after a
pause fails while it wakes up, so connecting is retried.
"""

from __future__ import annotations

import os
import sys
import time

SETTINGS = ("AZURE_SQL_SERVER", "AZURE_SQL_DATABASE", "AZURE_SQL_USER", "AZURE_SQL_PASSWORD")


def _quote(value: str) -> str:
    """Protect characters such as ; and } inside a connection string value."""
    return "{" + value.replace("}", "}}") + "}"


def connection_string(environment: dict[str, str]) -> str:
    missing = [name for name in SETTINGS if not environment.get(name)]
    if missing:
        raise SystemExit(f"Missing settings: {', '.join(missing)}")
    server, database, user, password = (environment[name].strip() for name in SETTINGS)
    return (
        f"Server=tcp:{server},1433;Database={_quote(database)};"
        f"UID={_quote(user)};PWD={_quote(password)};"
        "Encrypt=yes;TrustServerCertificate=no;"
    )


def connect(attempts: int = 6, wait_seconds: float = 20.0):
    """Connect, waiting up to about two minutes for a paused database."""
    import mssql_python  # Imported here so the unit tests need no packages.

    text = connection_string(dict(os.environ))
    for attempt in range(1, attempts + 1):
        try:
            return mssql_python.connect(text)
        except mssql_python.Error as error:
            print(f"Connection attempt {attempt} of {attempts} failed: {error}", file=sys.stderr)
            if attempt == attempts:
                raise
            time.sleep(wait_seconds)
    raise AssertionError("unreachable")
