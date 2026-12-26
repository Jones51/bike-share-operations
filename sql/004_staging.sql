-- Tables used only by the load. Safe to run again: existing rows are kept.
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');

-- The rows of the files being loaded, as in docs/data-contract.md. Emptied by
-- every load.
IF OBJECT_ID('stg.station_snapshot') IS NULL
    CREATE TABLE stg.station_snapshot (
        file_path varchar(200) NOT NULL,
        captured_at_utc datetime2(0) NOT NULL,
        network_id varchar(32) NOT NULL,
        station_id varchar(32) NOT NULL,
        station_name nvarchar(200) NOT NULL,
        latitude decimal(9, 6) NOT NULL,
        longitude decimal(9, 6) NOT NULL,
        bikes smallint NOT NULL,
        free_docks smallint NOT NULL,
        is_renting bit NULL,
        is_returning bit NULL,
        reported_at_utc datetime2(0) NULL
    );

-- Files already in the database, so each load reads only the new ones.
IF OBJECT_ID('stg.loaded_file') IS NULL
    CREATE TABLE stg.loaded_file (
        file_path varchar(200) NOT NULL CONSTRAINT pk_loaded_file PRIMARY KEY,
        station_rows int NOT NULL,
        loaded_at_utc datetime2(0) NOT NULL
            CONSTRAINT df_loaded_file_loaded_at DEFAULT SYSUTCDATETIME()
    );
