-- Fact tables of the model. Safe to run again: existing rows are kept.

-- One row per station and capture. Read by Power BI with DirectQuery.
-- The calculated columns are stored, so the date, the hour and the empty and
-- full rules are the same for every reader. Brazil time is UTC-3 all year.
IF OBJECT_ID('gold.fact_station_status') IS NULL
    CREATE TABLE gold.fact_station_status (
        captured_at_utc datetime2(0) NOT NULL,
        station_key int NOT NULL CONSTRAINT fk_station_status_station REFERENCES gold.dim_station,
        city_key tinyint NOT NULL CONSTRAINT fk_station_status_city REFERENCES gold.dim_city,
        bikes smallint NOT NULL CONSTRAINT ck_station_status_bikes CHECK (bikes >= 0),
        free_docks smallint NOT NULL CONSTRAINT ck_station_status_free_docks CHECK (free_docks >= 0),
        is_renting bit NULL,
        is_returning bit NULL,
        reported_at_utc datetime2(0) NULL,
        date_key AS CAST(DATEADD(hour, -3, captured_at_utc) AS date) PERSISTED NOT NULL
            CONSTRAINT fk_station_status_date REFERENCES gold.dim_date,
        hour_key AS CAST(DATEPART(hour, DATEADD(hour, -3, captured_at_utc)) AS tinyint) PERSISTED NOT NULL
            CONSTRAINT fk_station_status_hour REFERENCES gold.dim_hour,
        is_empty AS CAST(CASE WHEN bikes = 0 THEN 1 ELSE 0 END AS tinyint) PERSISTED NOT NULL,
        is_full AS CAST(CASE WHEN free_docks = 0 THEN 1 ELSE 0 END AS tinyint) PERSISTED NOT NULL,
        -- The key of the data contract: loading a file twice cannot add rows.
        CONSTRAINT pk_station_status PRIMARY KEY CLUSTERED (captured_at_utc, station_key)
            WITH (DATA_COMPRESSION = PAGE)
    );

-- Finds the last captures of a city, for the live page and the alert.
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'ix_station_status_city' AND object_id = OBJECT_ID('gold.fact_station_status'))
    CREATE INDEX ix_station_status_city
        ON gold.fact_station_status (city_key, captured_at_utc)
        WITH (DATA_COMPRESSION = PAGE);

-- Reads the history of one station.
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'ix_station_status_station' AND object_id = OBJECT_ID('gold.fact_station_status'))
    CREATE INDEX ix_station_status_station
        ON gold.fact_station_status (station_key, captured_at_utc)
        INCLUDE (bikes, free_docks)
        WITH (DATA_COMPRESSION = PAGE);

-- One row per station, date and hour with at least one capture. Imported by
-- Power BI. It holds counts, not shares, so the measures can follow the
-- averages of docs/metrics.md. An hour without a capture has no row.
IF OBJECT_ID('gold.fact_station_hourly') IS NULL
    CREATE TABLE gold.fact_station_hourly (
        date_key date NOT NULL CONSTRAINT fk_station_hourly_date REFERENCES gold.dim_date,
        hour_key tinyint NOT NULL CONSTRAINT fk_station_hourly_hour REFERENCES gold.dim_hour,
        station_key int NOT NULL CONSTRAINT fk_station_hourly_station REFERENCES gold.dim_station,
        city_key tinyint NOT NULL CONSTRAINT fk_station_hourly_city REFERENCES gold.dim_city,
        captures smallint NOT NULL CONSTRAINT ck_station_hourly_captures CHECK (captures > 0),
        empty_captures smallint NOT NULL,
        full_captures smallint NOT NULL,
        CONSTRAINT pk_station_hourly PRIMARY KEY CLUSTERED (date_key, hour_key, station_key)
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT ck_station_hourly_counts CHECK (
            empty_captures BETWEEN 0 AND captures AND full_captures BETWEEN 0 AND captures)
    );
