CREATE OR ALTER VIEW dbo.vw_pbi_route_summary AS
WITH RouteStats AS (
    SELECT
        destination,
        COUNT(*) AS all_airlines_flights,
        COUNT(DISTINCT airline) AS competing_airlines_cnt,
        SUM(CASE WHEN airline = 'HKE' THEN 1 ELSE 0 END) AS hke_flights,
        SUM(CASE WHEN airline = 'HKE' AND status_type = 'Dep' THEN 1 ELSE 0 END) AS hke_operated_flights,
        SUM(CASE WHEN airline = 'HKE' AND status_type = 'Cancelled' THEN 1 ELSE 0 END) AS hke_cancelled_cnt,
        SUM(CASE WHEN airline = 'HKE' AND status_type = 'Dep' AND delay_minutes <= 15 THEN 1 ELSE 0 END) AS hke_otp_15_cnt,
        AVG(CASE WHEN airline = 'HKE' AND status_type = 'Dep' THEN delay_minutes_floor_zero END) AS hke_avg_delay_pos_mins,
        MAX(CASE WHEN airline = 'HKE' AND status_type = 'Dep' THEN delay_minutes_floor_zero END) AS hke_max_delay_mins,
        SUM(
            CASE
                WHEN airline = 'HKE' AND actual_date IS NOT NULL
                     AND CAST(actual_date AS DATE) <> CAST(flight_date AS DATE)
                THEN 1 ELSE 0
            END
        ) AS hke_date_rollover_cnt
    FROM dbo.vw_flight_delays_no_duplicated_flights
    GROUP BY destination
)
SELECT
    destination,
    hke_flights,
    hke_operated_flights,
    all_airlines_flights,
    competing_airlines_cnt,
    CAST(100.0 * hke_flights / NULLIF(all_airlines_flights, 0) AS DECIMAL(5,2)) AS hke_route_share_pct,
    CAST(100.0 * hke_otp_15_cnt / NULLIF(hke_operated_flights, 0) AS DECIMAL(5,2)) AS otp_15_pct,
    CAST(ISNULL(hke_avg_delay_pos_mins, 0) AS DECIMAL(6,2)) AS avg_delay_pos_mins,
    ISNULL(hke_max_delay_mins, 0) AS max_delay_mins,
    hke_date_rollover_cnt,
    hke_cancelled_cnt,
    DENSE_RANK() OVER (ORDER BY hke_flights DESC, destination ASC) AS hke_route_volume_rank
FROM RouteStats
WHERE hke_flights > 0;
GO