-- Fills core.station_action with next option, priority and suggested move, as
-- defined in docs/metrics.md. Safe to run again: it rebuilds the table.
--
-- Open question in docs/metrics.md: a station with 0 bikes and 0 free docks is
-- treated here as empty.
CREATE OR ALTER PROCEDURE core.refresh_station_actions
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SELECT status.station_key, status.city_key, status.captured_at_utc, station.station_id,
        status.is_empty, status.is_full,
        status.bikes + status.free_docks AS capacity,
        CAST(status.bikes AS decimal(9, 1)) AS balance, -- Changes as moves are suggested.
        RADIANS(CAST(station.latitude AS float)) AS latitude,
        RADIANS(CAST(station.longitude AS float)) AS longitude
    INTO #station
    FROM gold.dim_city AS city
    CROSS APPLY (SELECT MAX(captured_at_utc) AS captured_at_utc
        FROM gold.fact_station_status WHERE city_key = city.city_key) AS last_capture
    JOIN gold.fact_station_status AS status
        ON status.city_key = city.city_key AND status.captured_at_utc = last_capture.captured_at_utc
    JOIN gold.dim_station AS station ON station.station_key = status.station_key;

    -- Straight line (haversine) from each station that needs action to the others in its city.
    SELECT problem.station_key, other.station_key AS other_key, other.station_id AS other_id,
        problem.is_empty, other.is_empty AS other_is_empty, other.is_full AS other_is_full,
        2 * 6371000 * ASIN(SQRT(
            SQUARE(SIN((other.latitude - problem.latitude) / 2))
            + COS(problem.latitude) * COS(other.latitude)
                * SQUARE(SIN((other.longitude - problem.longitude) / 2)))) AS meters
    INTO #distance
    FROM #station AS problem
    JOIN #station AS other
        ON other.city_key = problem.city_key AND other.station_key <> problem.station_key
    WHERE problem.is_empty = 1 OR problem.is_full = 1;

    SELECT problem.station_key, problem.city_key, problem.captured_at_utc, problem.is_empty, problem.capacity,
        next_option.other_key AS next_option_station_key, next_option.meters AS next_option_meters,
        ROW_NUMBER() OVER (PARTITION BY problem.city_key
            -- A station with no option at all comes first.
            ORDER BY IIF(next_option.meters IS NULL, 0, 1), next_option.meters DESC, problem.station_id) AS priority,
        CAST(NULL AS int) AS partner_station_key, CAST(NULL AS smallint) AS bikes_to_move
    INTO #action
    FROM #station AS problem
    OUTER APPLY (
        SELECT TOP (1) distance.other_key, distance.meters
        FROM #distance AS distance
        WHERE distance.station_key = problem.station_key
            AND ((problem.is_empty = 1 AND distance.other_is_empty = 0)
                OR (problem.is_empty = 0 AND distance.other_is_full = 0))
        ORDER BY distance.meters, distance.other_id) AS next_option
    WHERE problem.is_empty = 1 OR problem.is_full = 1;

    -- One station at a time, because each move changes what the partner has left.
    DECLARE @station_key int, @is_empty tinyint, @capacity int, @partner_key int, @bikes int;
    DECLARE action_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT station_key, is_empty, capacity FROM #action ORDER BY city_key, priority;
    OPEN action_cursor;
    FETCH NEXT FROM action_cursor INTO @station_key, @is_empty, @capacity;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @partner_key = NULL;

        SELECT TOP (1) @partner_key = partner.station_key,
            @bikes = FLOOR(LEAST(@capacity / 2.0, surplus.bikes))
        FROM #distance AS distance
        JOIN #station AS partner ON partner.station_key = distance.other_key
        -- Bikes away from half of its capacity, positive on the useful side.
        CROSS APPLY (SELECT IIF(@is_empty = 1, 1, -1) * (partner.balance - partner.capacity / 2.0) AS bikes) AS surplus
        WHERE distance.station_key = @station_key
            AND partner.is_empty = 0 AND partner.is_full = 0
            AND surplus.bikes >= 4
        ORDER BY distance.meters, partner.station_id;

        IF @partner_key IS NOT NULL AND @bikes > 0
        BEGIN
            UPDATE #station SET balance = balance - IIF(@is_empty = 1, 1, -1) * @bikes
            WHERE station_key = @partner_key;
            UPDATE #action SET partner_station_key = @partner_key, bikes_to_move = @bikes
            WHERE station_key = @station_key;
        END;

        FETCH NEXT FROM action_cursor INTO @station_key, @is_empty, @capacity;
    END;
    CLOSE action_cursor;
    DEALLOCATE action_cursor;

    BEGIN TRANSACTION;
    DELETE FROM core.station_action;
    INSERT INTO core.station_action (station_key, city_key, captured_at_utc, priority,
        next_option_station_key, next_option_meters, partner_station_key, bikes_to_move)
    SELECT station_key, city_key, captured_at_utc, priority,
        next_option_station_key, ROUND(next_option_meters, 0), partner_station_key, bikes_to_move
    FROM #action;
    COMMIT TRANSACTION;
END;
