CREATE OR ALTER VIEW dbo.vw_pbi_hke_flight_fact AS
WITH BaseHKE AS (
    SELECT
        flight_date,
        flight_no,
        airline,
        destination,
        scheduled_time,
        scheduled_dt,
        actual_time,
        actual_date,
        actual_dt,
        status,
        status_type,
        delay_minutes,
        delay_minutes_floor_zero,
        DATEPART(HOUR, scheduled_dt) AS sched_hour,
        CASE
            WHEN DATEPART(HOUR, scheduled_dt) BETWEEN 0 AND 5   THEN '01. Night / Red-Eye (00:00-05:59)'
            WHEN DATEPART(HOUR, scheduled_dt) BETWEEN 6 AND 9   THEN '02. Morning Bank (06:00-09:59)'
            WHEN DATEPART(HOUR, scheduled_dt) BETWEEN 10 AND 13 THEN '03. Midday Bank (10:00-13:59)'
            WHEN DATEPART(HOUR, scheduled_dt) BETWEEN 14 AND 17 THEN '04. Afternoon Bank (14:00-17:59)'
            WHEN DATEPART(HOUR, scheduled_dt) BETWEEN 18 AND 23 THEN '05. Evening Bank (18:00-23:59)'
        END AS departure_wave,
        LAG(scheduled_dt) OVER (PARTITION BY flight_date ORDER BY scheduled_dt) AS prev_sched_dt,
        LEAD(scheduled_dt) OVER (PARTITION BY flight_date ORDER BY scheduled_dt) AS next_sched_dt,
        AVG(CASE WHEN status_type = 'Dep' THEN delay_minutes_floor_zero END) OVER () AS overall_avg_delay,
        STDEV(CASE WHEN status_type = 'Dep' THEN delay_minutes_floor_zero END) OVER () AS overall_std_delay
    FROM dbo.vw_flight_delays_no_duplicated_flights
    WHERE airline = 'HKE'
)
SELECT
    f.flight_date,
    f.flight_no,
    f.destination,
    f.scheduled_dt,
    f.actual_dt,
    f.sched_hour,
    f.departure_wave,
    f.status,
    f.status_type,
    f.delay_minutes,
    f.delay_minutes_floor_zero,
    DATEDIFF(MINUTE, f.prev_sched_dt, f.scheduled_dt) AS mins_since_prev_hke_dep,
    DATEDIFF(MINUTE, f.scheduled_dt, f.next_sched_dt) AS mins_until_next_hke_dep,
    (
        SELECT COUNT(*)
        FROM BaseHKE w
        WHERE w.flight_date = f.flight_date
          AND w.scheduled_dt >= DATEADD(MINUTE, -30, f.scheduled_dt)
          AND w.scheduled_dt <= DATEADD(MINUTE,  30, f.scheduled_dt)
    ) AS hke_flights_within_60m_window,
    CASE
        WHEN f.actual_date IS NOT NULL AND CAST(f.actual_date AS DATE) <> CAST(f.flight_date AS DATE) THEN 1
        ELSE 0
    END AS is_date_rollover,
    CASE
        WHEN f.status_type = 'Dep' AND f.delay_minutes <= 15 THEN 1
        ELSE 0
    END AS is_otp_15,
    CAST(
        CASE
            WHEN f.status_type = 'Dep' AND f.overall_std_delay > 0
            THEN (f.delay_minutes_floor_zero - f.overall_avg_delay) / f.overall_std_delay
            ELSE NULL
        END AS DECIMAL(5,2)
    ) AS delay_z_score,
    CASE
        WHEN f.status_type = 'Cancelled' THEN 'Cancelled'
        WHEN f.delay_minutes < -15 THEN 'Early Outlier (<-15m)'
        WHEN f.delay_minutes_floor_zero >= 60 THEN 'Severe Delay (>=60m)'
        WHEN f.overall_std_delay > 0
             AND (f.delay_minutes_floor_zero - f.overall_avg_delay) / f.overall_std_delay >= 2.0
             THEN 'Statistical Outlier (Z>=2)'
        ELSE 'Normal'
    END AS anomaly_flag
FROM BaseHKE f;
GO