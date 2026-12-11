--Schedule Stability & Outlier Detection (NTILE / Percentile & Z-Score Style)

WITH RankedDelays AS (
    SELECT
        flight_date,
        flight_no,
        destination,
        scheduled_dt,
        actual_dt,
        status,
        delay_minutes,
        delay_minutes_floor_zero,
        PERCENT_RANK() OVER (ORDER BY delay_minutes_floor_zero) AS delay_pct_rank,
        AVG(delay_minutes_floor_zero) OVER () AS overall_avg_delay,
        STDEV(delay_minutes_floor_zero) OVER () AS overall_std_delay
    FROM vw_flight_delays_no_duplicated_flights
    WHERE airline = 'HKE'
      AND status_type = 'Dep'
)
SELECT
    flight_date,
    flight_no,
    destination,
    scheduled_dt,
    actual_dt,
    status,
    delay_minutes,
    delay_minutes_floor_zero,
    CAST(
        (delay_minutes_floor_zero - overall_avg_delay) / NULLIF(overall_std_delay, 0)
        AS DECIMAL(5,2)
    ) AS delay_z_score,
    CASE
        WHEN delay_minutes < -15 THEN 'Early Outlier'
        WHEN delay_minutes_floor_zero >= 60 THEN 'Severe Delay (>=60m)'
        WHEN (delay_minutes_floor_zero - overall_avg_delay) / NULLIF(overall_std_delay, 0) >= 2.0 THEN 'Statistical Outlier (Z>=2)'
        ELSE 'Normal'
    END AS anomaly_flag
FROM RankedDelays
WHERE delay_minutes < -15
   OR delay_minutes_floor_zero >= 60
   OR (delay_minutes_floor_zero - overall_avg_delay) / NULLIF(overall_std_delay, 0) >= 2.0
ORDER BY delay_minutes_floor_zero DESC;