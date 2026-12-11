USE DeptFlights;
GO

CREATE OR ALTER VIEW dbo.vw_flight_delays_no_duplicated_flights AS
WITH RankedPhysicalFlights AS (
    SELECT
        flight_date,
        flight_no,
        airline,
        destination,
        scheduled_time,
        status,
        status_type,
        actual_time,
        actual_date,
        observed_at,
        ROW_NUMBER() OVER (
            PARTITION BY flight_date, airline, destination, scheduled_time
            ORDER BY
                observed_at DESC,
                CASE WHEN actual_time IS NOT NULL THEN 0 ELSE 1 END,
                flight_no ASC
        ) AS rn
    FROM dbo.flight_departures
),
PhysicalFlights AS (
    SELECT
        flight_date,
        flight_no,
        airline,
        destination,
        scheduled_time,
        status,
        status_type,
        actual_time,
        actual_date
    FROM RankedPhysicalFlights
    WHERE rn = 1
),
FlightTimestamps AS (
    SELECT
        flight_date,
        flight_no,
        airline,
        destination,
        scheduled_time,
        status,
        status_type,
        actual_time,
        actual_date,
        DATEADD(
            SECOND,
            DATEDIFF(SECOND, '00:00:00', scheduled_time),
            CAST(flight_date AS DATETIME2(0))
        ) AS scheduled_dt,
        CASE
            WHEN actual_time IS NOT NULL THEN
                DATEADD(
                    SECOND,
                    DATEDIFF(SECOND, '00:00:00', actual_time),
                    CAST(COALESCE(actual_date, flight_date) AS DATETIME2(0))
                )
        END AS actual_dt
    FROM PhysicalFlights
),
FlightDelayBase AS (
    SELECT
        flight_date,
        flight_no,
        airline,
        destination,
        scheduled_time,
        status,
        status_type,
        actual_time,
        actual_date,
        scheduled_dt,
        actual_dt,
        CASE
            WHEN actual_time IS NOT NULL THEN
                DATEDIFF(MINUTE, scheduled_dt, actual_dt)
        END AS delay_minutes
    FROM FlightTimestamps
)
SELECT
    flight_date,
    flight_no,
    airline,
    destination,
    scheduled_time,
    status,
    status_type,
    actual_time,
    actual_date,
    scheduled_dt,
    actual_dt,
    delay_minutes,
    CASE
        WHEN actual_time IS NOT NULL THEN
            CASE
                WHEN delay_minutes < 0 THEN 0
                ELSE delay_minutes
            END
    END AS delay_minutes_floor_zero
FROM FlightDelayBase;
GO