--Rolling Departure Clustering & Crew Duty Compression

WITH HKE_Flights AS (
    SELECT
        flight_date,
        flight_no,
        destination,
        scheduled_dt,
        actual_dt,
        status_type,
        delay_minutes_floor_zero,
        LAG(scheduled_dt) OVER (PARTITION BY flight_date ORDER BY scheduled_dt) AS prev_sched_dt,
        LEAD(scheduled_dt) OVER (PARTITION BY flight_date ORDER BY scheduled_dt) AS next_sched_dt
    FROM vw_flight_delays_no_duplicated_flights
    WHERE airline = 'HKE'
)
SELECT
    f.flight_date,
    f.flight_no,
    f.destination,
    f.scheduled_dt,
    DATEDIFF(MINUTE, f.prev_sched_dt, f.scheduled_dt) AS mins_since_prev_hke_dep,
    DATEDIFF(MINUTE, f.scheduled_dt, f.next_sched_dt) AS mins_until_next_hke_dep,
    (
        SELECT COUNT(*)
        FROM HKE_Flights w
        WHERE w.flight_date = f.flight_date
          AND w.scheduled_dt >= DATEADD(MINUTE, -30, f.scheduled_dt)
          AND w.scheduled_dt <= DATEADD(MINUTE,  30, f.scheduled_dt)
    ) AS hke_flights_within_60m_window,
    f.delay_minutes_floor_zero
FROM HKE_Flights f
ORDER BY f.flight_date, f.scheduled_dt;