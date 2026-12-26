-- Moves stg.station_snapshot into the model, all or nothing. Loading the same
-- file again adds no rows. Returns the number of rows added to gold.fact_station_status.
CREATE OR ALTER PROCEDURE stg.load_snapshots
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS (SELECT 1 FROM stg.station_snapshot AS snapshot
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_city AS city WHERE city.network_id = snapshot.network_id))
        THROW 50001, 'A file has a network that is not in gold.dim_city.', 1;

    DECLARE @added int;

    BEGIN TRANSACTION;

    WITH latest AS (
        SELECT snapshot.*, city.city_key,
            ROW_NUMBER() OVER (PARTITION BY snapshot.station_id ORDER BY snapshot.captured_at_utc DESC) AS position
        FROM stg.station_snapshot AS snapshot
        JOIN gold.dim_city AS city ON city.network_id = snapshot.network_id
    )
    INSERT INTO gold.dim_station (station_id, city_key, station_name, latitude, longitude)
    SELECT latest.station_id, latest.city_key, latest.station_name, latest.latitude, latest.longitude
    FROM latest
    WHERE latest.position = 1
        AND NOT EXISTS (SELECT 1 FROM gold.dim_station AS station WHERE station.station_id = latest.station_id);

    INSERT INTO gold.fact_station_status (
        captured_at_utc, station_key, city_key, bikes, free_docks, is_renting, is_returning, reported_at_utc)
    SELECT snapshot.captured_at_utc, station.station_key, station.city_key, snapshot.bikes, snapshot.free_docks,
        snapshot.is_renting, snapshot.is_returning, snapshot.reported_at_utc
    FROM stg.station_snapshot AS snapshot
    JOIN gold.dim_station AS station ON station.station_id = snapshot.station_id
    WHERE NOT EXISTS (
        SELECT 1 FROM gold.fact_station_status AS status
        WHERE status.captured_at_utc = snapshot.captured_at_utc AND status.station_key = station.station_key);
    SET @added = @@ROWCOUNT;

    -- Name and position follow the newest capture, also when an old file arrives late.
    UPDATE station
    SET station_name = snapshot.station_name, latitude = snapshot.latitude, longitude = snapshot.longitude
    FROM gold.dim_station AS station
    JOIN stg.station_snapshot AS snapshot ON snapshot.station_id = station.station_id
    WHERE snapshot.captured_at_utc = (
            SELECT MAX(status.captured_at_utc) FROM gold.fact_station_status AS status
            WHERE status.station_key = station.station_key)
        AND (station.station_name <> snapshot.station_name
            OR station.latitude <> snapshot.latitude OR station.longitude <> snapshot.longitude);

    -- Rebuild only the hours that these files touch.
    SELECT DISTINCT DATETIMEFROMPARTS(YEAR(captured_at_utc), MONTH(captured_at_utc), DAY(captured_at_utc),
        DATEPART(hour, captured_at_utc), 0, 0, 0) AS hour_start_utc
    INTO #touched_hour
    FROM stg.station_snapshot;

    DELETE hourly
    FROM gold.fact_station_hourly AS hourly
    JOIN #touched_hour AS touched
        ON hourly.date_key = CAST(DATEADD(hour, -3, touched.hour_start_utc) AS date)
        AND hourly.hour_key = DATEPART(hour, DATEADD(hour, -3, touched.hour_start_utc));

    INSERT INTO gold.fact_station_hourly (
        date_key, hour_key, station_key, city_key, captures, empty_captures, full_captures)
    SELECT status.date_key, status.hour_key, status.station_key, status.city_key,
        COUNT(*), SUM(status.is_empty), SUM(status.is_full)
    FROM #touched_hour AS touched
    JOIN gold.fact_station_status AS status
        ON status.captured_at_utc >= touched.hour_start_utc
        AND status.captured_at_utc < DATEADD(hour, 1, touched.hour_start_utc)
    GROUP BY status.date_key, status.hour_key, status.station_key, status.city_key;

    INSERT INTO stg.loaded_file (file_path, station_rows)
    SELECT snapshot.file_path, COUNT(*)
    FROM stg.station_snapshot AS snapshot
    WHERE NOT EXISTS (SELECT 1 FROM stg.loaded_file AS loaded WHERE loaded.file_path = snapshot.file_path)
    GROUP BY snapshot.file_path;

    DELETE FROM stg.station_snapshot;

    COMMIT TRANSACTION;

    -- Created by script 007. The snapshot is already saved if this fails.
    EXEC core.refresh_station_actions;

    SELECT @added AS rows_added;
END;
