--Route Reliability, Delay Exposure & Red-Eye / Day-Rollover Flags

SELECT
    destination,
    COUNT(*) AS total_flights,
    SUM(CASE WHEN status_type = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_cnt,
    SUM(CASE WHEN status_type = 'Dep' AND delay_minutes <= 15 THEN 1 ELSE 0 END) AS on_time_15m_cnt,
    CAST(
        100.0 * SUM(CASE WHEN status_type = 'Dep' AND delay_minutes <= 15 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN status_type = 'Dep' THEN 1 ELSE 0 END), 0)
        AS DECIMAL(5,2)
    ) AS otp_15_pct,
    CAST(AVG(CASE WHEN status_type = 'Dep' THEN delay_minutes_floor_zero END) AS DECIMAL(6,2)) AS avg_delay_pos_mins,
    MAX(CASE WHEN status_type = 'Dep' THEN delay_minutes_floor_zero END) AS max_delay_mins,
    SUM(CASE WHEN actual_date IS NOT NULL AND CAST(actual_date AS DATE) <> CAST(flight_date AS DATE) THEN 1 ELSE 0 END) AS date_rollover_cnt
FROM vw_flight_delays_no_duplicated_flights
WHERE airline = 'HKE'
GROUP BY destination
HAVING COUNT(*) >= 3
ORDER BY avg_delay_pos_mins DESC, total_flights DESC;