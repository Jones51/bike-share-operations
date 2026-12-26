-- What to do about each station that needs action in the last capture of its
-- city. Calculated once per load, so the live page only reads the result.
-- Safe to run again: existing rows are kept.
IF SCHEMA_ID('core') IS NULL EXEC('CREATE SCHEMA core');

IF OBJECT_ID('core.station_action') IS NULL
    CREATE TABLE core.station_action (
        station_key int NOT NULL CONSTRAINT pk_station_action PRIMARY KEY
            CONSTRAINT fk_station_action_station REFERENCES gold.dim_station,
        city_key tinyint NOT NULL CONSTRAINT fk_station_action_city REFERENCES gold.dim_city,
        captured_at_utc datetime2(0) NOT NULL,
        priority smallint NOT NULL,
        next_option_station_key int NULL
            CONSTRAINT fk_station_action_next_option REFERENCES gold.dim_station,
        next_option_meters int NULL,
        partner_station_key int NULL
            CONSTRAINT fk_station_action_partner REFERENCES gold.dim_station,
        bikes_to_move smallint NULL
    );
