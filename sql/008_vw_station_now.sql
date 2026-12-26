-- The live page and the alert: one row per station in the last capture of its
-- city. Read by Power BI with DirectQuery. Rules in docs/metrics.md.
CREATE OR ALTER VIEW gold.vw_station_now
AS
SELECT
    status.station_key,
    status.city_key,
    status.captured_at_utc,
    DATEADD(hour, -3, status.captured_at_utc) AS captured_at_brt,
    status.bikes,
    status.free_docks,
    status.is_empty,
    status.is_full,
    CAST(IIF(status.is_empty = 1 OR status.is_full = 1, 1, 0) AS tinyint) AS needs_action,
    -- Empty in both of the last two captures of the city, or full in both.
    CAST(IIF((status.is_empty = 1 AND previous.is_empty = 1)
        OR (status.is_full = 1 AND previous.is_full = 1), 1, 0) AS tinyint) AS is_critical,
    status.is_renting,
    status.is_returning,
    status.reported_at_utc,
    station_action.priority,
    next_option.station_name AS next_option_station,
    station_action.next_option_meters,
    partner.station_name AS move_partner_station,
    station_action.bikes_to_move
FROM gold.dim_city AS city
CROSS APPLY (SELECT MAX(captured_at_utc) AS captured_at_utc
    FROM gold.fact_station_status WHERE city_key = city.city_key) AS last_capture
OUTER APPLY (SELECT MAX(captured_at_utc) AS captured_at_utc
    FROM gold.fact_station_status
    WHERE city_key = city.city_key AND captured_at_utc < last_capture.captured_at_utc) AS previous_capture
JOIN gold.fact_station_status AS status
    ON status.city_key = city.city_key AND status.captured_at_utc = last_capture.captured_at_utc
LEFT JOIN gold.fact_station_status AS previous
    ON previous.captured_at_utc = previous_capture.captured_at_utc AND previous.station_key = status.station_key
-- The capture time keeps actions of an older capture off the page.
LEFT JOIN core.station_action AS station_action
    ON station_action.station_key = status.station_key AND station_action.captured_at_utc = status.captured_at_utc
LEFT JOIN gold.dim_station AS next_option ON next_option.station_key = station_action.next_option_station_key
LEFT JOIN gold.dim_station AS partner ON partner.station_key = station_action.partner_station_key;
