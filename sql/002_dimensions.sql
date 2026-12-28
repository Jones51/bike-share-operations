-- Dimension tables of the model. Safe to run again: existing rows are kept.
-- Dates and hours are Brazil time (UTC-3), as the report shows them.
IF SCHEMA_ID('gold') IS NULL EXEC('CREATE SCHEMA gold');

IF OBJECT_ID('gold.dim_city') IS NULL
    CREATE TABLE gold.dim_city (
        city_key tinyint NOT NULL CONSTRAINT pk_dim_city PRIMARY KEY,
        network_id varchar(32) NOT NULL CONSTRAINT uq_dim_city_network UNIQUE,
        city_name nvarchar(50) NOT NULL
    );

-- One row per station seen in any capture. The load adds stations and updates
-- their name and position.
IF OBJECT_ID('gold.dim_station') IS NULL
    CREATE TABLE gold.dim_station (
        station_key int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_dim_station PRIMARY KEY,
        station_id varchar(32) NOT NULL CONSTRAINT uq_dim_station_id UNIQUE,
        city_key tinyint NOT NULL CONSTRAINT fk_dim_station_city REFERENCES gold.dim_city,
        station_name nvarchar(200) NOT NULL,
        latitude decimal(9, 6) NOT NULL,
        longitude decimal(9, 6) NOT NULL
    );

IF OBJECT_ID('gold.dim_date') IS NULL
    CREATE TABLE gold.dim_date (
        date_key date NOT NULL CONSTRAINT pk_dim_date PRIMARY KEY,
        year_number smallint NOT NULL,
        month_number tinyint NOT NULL,
        month_name varchar(9) NOT NULL,
        weekday_number tinyint NOT NULL, -- 1 is Monday. Sorts weekday_name.
        weekday_name varchar(9) NOT NULL,
        is_weekend bit NOT NULL
    );

IF OBJECT_ID('gold.dim_hour') IS NULL
    CREATE TABLE gold.dim_hour (
        hour_key tinyint NOT NULL CONSTRAINT pk_dim_hour PRIMARY KEY,
        hour_label char(5) NOT NULL,
        is_demand_hour bit NOT NULL -- 05:00 to 23:59, the hours of docs/metrics.md.
    );

INSERT INTO gold.dim_city (city_key, network_id, city_name)
SELECT source.city_key, source.network_id, source.city_name
FROM (VALUES (1, 'bikesampa', N'São Paulo'), (2, 'bikerio', N'Rio de Janeiro'))
    AS source (city_key, network_id, city_name)
WHERE NOT EXISTS (SELECT 1 FROM gold.dim_city AS city WHERE city.city_key = source.city_key);

-- Whole years, because Power BI date tables need them. Names are written here
-- instead of using DATENAME, which follows the language of the login.
INSERT INTO gold.dim_date (date_key, year_number, month_number, month_name, weekday_number, weekday_name, is_weekend)
SELECT
    day.date_key,
    YEAR(day.date_key),
    MONTH(day.date_key),
    CHOOSE(MONTH(day.date_key), 'January', 'February', 'March', 'April', 'May', 'June', 'July',
        'August', 'September', 'October', 'November', 'December'),
    week.weekday_number,
    CHOOSE(week.weekday_number, 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'),
    IIF(week.weekday_number >= 6, 1, 0)
FROM GENERATE_SERIES(0, DATEDIFF(day, '20260101', '20301231')) AS series
CROSS APPLY (SELECT CAST(DATEADD(day, series.value, '20260101') AS date) AS date_key) AS day
-- 1900-01-01 was a Monday.
CROSS APPLY (SELECT DATEDIFF(day, '19000101', day.date_key) % 7 + 1 AS weekday_number) AS week
WHERE NOT EXISTS (SELECT 1 FROM gold.dim_date AS existing WHERE existing.date_key = day.date_key);

INSERT INTO gold.dim_hour (hour_key, hour_label, is_demand_hour)
SELECT series.value, CONCAT(RIGHT(CONCAT('0', series.value), 2), ':00'), IIF(series.value >= 5, 1, 0)
FROM GENERATE_SERIES(0, 23) AS series
WHERE NOT EXISTS (SELECT 1 FROM gold.dim_hour AS existing WHERE existing.hour_key = series.value);

-- Names loaded before the load removed outer spaces. The length is compared
-- because SQL Server ignores spaces at the end when it compares text.
UPDATE gold.dim_station
SET station_name = TRIM(station_name)
WHERE DATALENGTH(station_name) <> DATALENGTH(TRIM(station_name));
