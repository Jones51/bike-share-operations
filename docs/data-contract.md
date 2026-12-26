# Data contract

The database and the ingestion are built in parallel, and both follow this file. A change here needs its own pull request.

## Snapshot files

`snapshots/date=YYYY-MM-DD/<HHMMSS>_<network>.csv.gz` in the `data` branch, with date and time in UTC. UTF-8, comma separated, with a header.

| Column | Type | Meaning |
|---|---|---|
| `captured_at_utc` | datetime | When this project called the API. The same value for both cities in one capture |
| `network_id` | text | `bikesampa` (São Paulo) or `bikerio` (Rio de Janeiro) |
| `station_id` | text(32) | Station key in the API |
| `station_name` | text | As the operator writes it, including the number |
| `latitude`, `longitude` | decimal | Position |
| `bikes` | integer | Bikes ready to rent |
| `free_docks` | integer | Docks ready for a return |
| `is_renting`, `is_returning` | 0, 1 or empty | Whether the station accepts rentals and returns |
| `reported_at_utc` | datetime or empty | When the operator last reported the station |

The API's own `timestamp` field is ignored because it holds the time of the API's poll, not of the station's report.

## Rules

- **Key:** one row per `station_id` and `captured_at_utc`. Loading a file twice must not add rows.
- **Empty station:** `bikes = 0`. **Full station:** `free_docks = 0`.
- **Critical station:** empty in both of the last two captures, or full in both.
- **Times:** stored in UTC. The report shows Brazil time (UTC-3).

## Gold tables and Power BI storage modes

| Object | Grain | Mode |
|---|---|---|
| `gold.vw_station_now` | Station, last capture | DirectQuery |
| `gold.fact_station_status` | Station and capture | DirectQuery |
| `gold.fact_station_hourly` | Station and hour | Import |
| `gold.dim_station`, `gold.dim_city`, `gold.dim_date`, `gold.dim_hour` | One row per item | Dual |
